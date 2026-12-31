import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/device_code.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/data/account_deletion_service.dart';
import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/local_session_store.dart';
import 'package:bukutimbang/features/account/data/native_google_sign_in.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Repository responsible for sign-in, device registration (`kode_hp`),
/// local session restoration, device revocation, and backup account linking.
class AccountRepository {
  final PowerSyncDatabase _db;
  final AuthClient _authClient;
  final LocalSessionStore _sessionStore;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final String Function() _generateDeviceCode;
  final String? _deviceName;
  final AccountDeletionService _deletionService;

  AccountRepository({
    required PowerSyncDatabase db,
    required AuthClient authClient,
    required LocalSessionStore sessionStore,
    required Clock clock,
    required IdGenerator idGenerator,
    String Function()? generateCode,
    String? deviceName,
    AccountDeletionService? deletionService,
  }) : _db = db,
       _authClient = authClient,
       _sessionStore = sessionStore,
       _clock = clock,
       _idGenerator = idGenerator,
       _generateDeviceCode = generateCode ?? generateDeviceCode,
       _deviceName = deviceName,
       _deletionService = deletionService ?? LocalAccountDeletionService(db);

  /// Returns the permanent `kode_hp` for this installation, generating and
  /// persisting it once if not yet created.
  Future<String> getOrCreateDeviceCode() async {
    final existing = await _sessionStore.readDeviceCode();
    if (existing != null && isValidDeviceCode(existing)) {
      return existing;
    }
    final generated = _generateDeviceCode();
    await _sessionStore.writeDeviceCode(generated);
    return generated;
  }

  /// Returns the permanent `perangkat.id` for this installation.
  Future<String> getOrCreateDeviceId() async {
    final existing = await _sessionStore.readDeviceId();
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final generated = _idGenerator.nextId();
    await _sessionStore.writeDeviceId(generated);
    return generated;
  }

  /// Signs in with Google, upserts `akun` and `perangkat` in a single local
  /// transaction, and persists the session for offline startup.
  Future<({AuthSignInResult result, UserSession? session})>
  signInWithGoogle() async {
    final result = await _authClient.signInWithGoogle();
    if (result is! AuthSignInSuccess) {
      return (result: result, session: null);
    }

    final session = await _persistAuthenticatedUser(result);
    return (result: result, session: session);
  }

  /// Upserts `akun` and `perangkat` in a single local transaction and persists
  /// the resulting [UserSession] locally.
  Future<UserSession> _persistAuthenticatedUser(
    AuthSignInSuccess result,
  ) async {
    final now = _clock.nowIsoUtc();
    final deviceCode = await getOrCreateDeviceCode();
    final deviceId = await getOrCreateDeviceId();

    await _db.writeTransaction((tx) async {
      // Write `perangkat` BEFORE `akun` so registering a second phone for an
      // existing account passes Supabase's `perangkat_pemanggil_aktif()` check
      // before `akun` (and all subsequent mutations) are uploaded.
      final existingDevice = await tx.getOptional(
        'SELECT id FROM perangkat WHERE id = ?',
        [deviceId],
      );
      if (existingDevice == null) {
        await tx.execute(
          '''
          INSERT INTO perangkat (
            id, dibuat_pada, dibuat_oleh, kode_hp, akun_id, nama_hp,
            terakhir_tersambung, dikeluarkan_pada
          ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL)
          ''',
          [
            deviceId,
            now,
            result.accountId,
            deviceCode,
            result.accountId,
            _deviceName,
            now,
          ],
        );
      } else {
        await tx.execute(
          '''
          UPDATE perangkat
          SET akun_id = ?, nama_hp = ?, terakhir_tersambung = ?,
              dikeluarkan_pada = NULL
          WHERE id = ?
          ''',
          [result.accountId, _deviceName, now, deviceId],
        );
      }

      final existingAccount = await tx.getOptional(
        'SELECT id FROM akun WHERE id = ?',
        [result.accountId],
      );
      if (existingAccount == null) {
        await tx.execute(
          '''
          INSERT INTO akun (id, dibuat_pada, dibuat_oleh, kode_hp, nama)
          VALUES (?, ?, ?, ?, ?)
          ''',
          [result.accountId, now, result.accountId, deviceCode, result.name],
        );
      } else {
        await tx.execute(
          'UPDATE akun SET nama = ? WHERE id = ?',
          [result.name, result.accountId],
        );
      }
    });

    final previous = await _sessionStore.readSession();
    final session = UserSession(
      accountId: result.accountId,
      name: result.name,
      deviceId: deviceId,
      deviceCode: deviceCode,
      activeMode: previous?.accountId == result.accountId
          ? previous?.activeMode
          : null,
      signedInAt: previous?.accountId == result.accountId
          ? previous!.signedInAt
          : now,
      backupGoogleEmail:
          result.backupGoogleEmail ??
          (previous?.accountId == result.accountId
              ? previous?.backupGoogleEmail
              : null),
      consentVersion: previous?.accountId == result.accountId
          ? previous?.consentVersion
          : null,
      consentAcceptedAt: previous?.accountId == result.accountId
          ? previous?.consentAcceptedAt
          : null,
    );

    await _sessionStore.writeSession(session);
    return session;
  }

  /// Restores the last local session without requiring internet access.
  ///
  /// When no matching local session exists yet, checks whether an external
  /// OAuth callback (e.g. Flutter Web redirect or Android deep link) already
  /// established a Supabase session and provisions local `akun` / `perangkat`
  /// automatically. Also checks whether this device has been revoked in the
  /// local `perangkat` table.
  Future<UserSession?> restoreSession() async {
    var session = await _sessionStore.readSession();
    final remoteUser = _authClient.currentAuthenticatedUser();
    if (remoteUser != null &&
        (session == null || session.accountId != remoteUser.accountId)) {
      session = await _persistAuthenticatedUser(remoteUser);
    } else if (remoteUser != null &&
        session != null &&
        remoteUser.backupGoogleEmail != null &&
        remoteUser.backupGoogleEmail != session.backupGoogleEmail) {
      session = session.copyWith(
        backupGoogleEmail: remoteUser.backupGoogleEmail,
      );
      await _sessionStore.writeSession(session);
    }
    if (session == null) return null;

    final deviceRow = await _db.getOptional(
      'SELECT dikeluarkan_pada FROM perangkat WHERE id = ?',
      [session.deviceId],
    );
    final revokedAt = deviceRow?['dikeluarkan_pada'] as String?;
    final isRevoked = revokedAt != null && revokedAt.isNotEmpty;
    if (isRevoked != session.isDeviceRevoked) {
      final updated = session.copyWith(isDeviceRevoked: isRevoked);
      await _sessionStore.writeSession(updated);
      return updated;
    }
    return session;
  }

  /// Persists the chosen mode on device.
  Future<UserSession> selectMode(AppMode mode) async {
    final current = await _sessionStore.readSession();
    if (current == null) {
      throw StateError('Cannot select mode without an active session');
    }
    final updated = current.copyWith(activeMode: mode);
    await _sessionStore.writeSession(updated);
    return updated;
  }

  /// Counts local mutations still waiting in PowerSync's upload queue.
  Future<int> pendingUploadCount() async {
    final row = await _db.get('SELECT COUNT(*) AS total FROM ps_crud');
    return (row['total'] as int?) ?? 0;
  }

  /// Signs out from the current account.
  ///
  /// Throws [UnsyncedChangesException] if unsynced records exist and [force]
  /// is `false`.
  Future<void> signOut({bool force = false}) async {
    if (!force) {
      final pending = await pendingUploadCount();
      if (pending > 0) {
        throw UnsyncedChangesException(pending);
      }
    }
    final current = await _sessionStore.readSession();
    if (current != null && current.deviceId.isNotEmpty) {
      await _db.execute(
        'UPDATE perangkat SET token_kabar = NULL WHERE id = ?',
        [current.deviceId],
      );
    }
    await _authClient.signOut();
    await _sessionStore.clearSession();
  }

  /// Lists all devices registered to [accountId].
  Future<List<DeviceRecord>> listDevices(String accountId) async {
    final rows = await _db.getAll(
      '''
      SELECT id, akun_id, kode_hp, nama_hp, terakhir_tersambung, dikeluarkan_pada
      FROM perangkat
      WHERE akun_id = ?
      ORDER BY dibuat_pada DESC
      ''',
      [accountId],
    );
    return rows
        .map(
          (row) => DeviceRecord(
            id: row['id'] as String,
            accountId: row['akun_id'] as String,
            deviceCode: row['kode_hp'] as String,
            deviceName: row['nama_hp'] as String?,
            lastConnectedAt: row['terakhir_tersambung'] as String?,
            revokedAt: row['dikeluarkan_pada'] as String?,
          ),
        )
        .toList(growable: false);
  }

  /// Marks a device as revoked (`dikeluarkan_pada`) so it can no longer upload
  /// or receive synced data.
  Future<void> revokeDevice(String deviceId) async {
    final now = _clock.nowIsoUtc();
    await _db.execute(
      'UPDATE perangkat SET dikeluarkan_pada = ? WHERE id = ?',
      [now, deviceId],
    );

    final current = await _sessionStore.readSession();
    if (current != null && current.deviceId == deviceId) {
      await _sessionStore.writeSession(
        current.copyWith(isDeviceRevoked: true),
      );
      // Revoke remote Supabase session as well (`ENH-20`), ignoring offline errors.
      try {
        await _authClient.signOut();
      } catch (_) {}
    }
  }

  /// Returns true if [accountId] already owns any business, plot, tenancy, or
  /// receipt records. Used to enforce the rule that two accounts that already
  /// have data cannot be linked.
  Future<bool> accountHasData(String accountId) async {
    final checks = [
      ('bisnis', 'pemilik_akun_id'),
      ('lahan', 'pemilik_akun_id'),
      ('garapan', 'penggarap_akun_id'),
      ('nota', 'dibuat_oleh'),
    ];
    for (final (table, column) in checks) {
      final row = await _db.get(
        'SELECT COUNT(*) AS total FROM $table WHERE $column = ?',
        [accountId],
      );
      if (((row['total'] as int?) ?? 0) > 0) {
        return true;
      }
    }
    return false;
  }

  /// Links a backup Google account to the current account.
  ///
  /// Rejects linking if [candidateBackupAccountId] already has existing data.
  Future<({BackupLinkResult result, UserSession? session})>
  linkBackupGoogleAccount({String? candidateBackupAccountId}) async {
    final current = await _sessionStore.readSession();
    if (current == null) {
      return (
        result: const BackupLinkFailure('Belum masuk ke akun'),
        session: null,
      );
    }

    if (candidateBackupAccountId != null &&
        candidateBackupAccountId != current.accountId &&
        await accountHasData(candidateBackupAccountId)) {
      return (
        result: const BackupLinkRejectedHasData(),
        session: current,
      );
    }

    final result = await _authClient.linkBackupGoogleAccount();
    if (result is BackupLinkSuccess) {
      final updated = current.copyWith(backupGoogleEmail: result.backupEmail);
      await _sessionStore.writeSession(updated);
      return (result: result, session: updated);
    }
    return (result: result, session: current);
  }

  /// Saves the accepted consent policy [version] and timestamp to `akun` and
  /// the local session (`UC-03-T1`).
  Future<UserSession> acceptConsent(String version) async {
    final current = await _sessionStore.readSession();
    if (current == null) {
      throw StateError('Cannot accept consent without an active session');
    }
    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      UPDATE akun
      SET persetujuan_versi = ?, persetujuan_pada = ?
      WHERE id = ?
      ''',
      [version, now, current.accountId],
    );
    final updated = current.copyWith(
      consentVersion: version,
      consentAcceptedAt: now,
    );
    await _sessionStore.writeSession(updated);
    return updated;
  }

  /// Counts active tenancies and unpaid debts linked to [accountId] so the
  /// delete-account screen can warn the user before confirming.
  Future<AccountDeletionSummary> loadDeletionSummary(String accountId) async {
    final tenancyRow = await _db.get(
      '''
      SELECT COUNT(*) AS total
      FROM garapan
      WHERE penggarap_akun_id = ?
        AND status IN ('menunggu', 'aktif', 'penyelesaian', 'belum_sepakat')
      ''',
      [accountId],
    );
    final debtRow = await _db.get(
      '''
      SELECT COUNT(*) AS total
      FROM (
        SELECT a.id
        FROM anggota a
        JOIN buku_kas bk ON bk.anggota_id = a.id
        WHERE a.akun_id = ?
        GROUP BY a.id
        HAVING COALESCE(SUM(bk.efek_utang), 0) > 0
      )
      ''',
      [accountId],
    );

    return AccountDeletionSummary(
      activeTenancyCount: (tenancyRow['total'] as int?) ?? 0,
      activeDebtCount: (debtRow['total'] as int?) ?? 0,
    );
  }

  /// Deletes/anonymizes the active account (`UC-03-T2` & `UC-03-T3`).
  ///
  /// Rejected when offline (`isOnline == false`).
  Future<AccountDeletionResult> deleteAccount({required bool isOnline}) async {
    if (!isOnline) {
      return const AccountDeletionOfflineRejected();
    }
    final current = await _sessionStore.readSession();
    if (current == null) {
      return const AccountDeletionFailure('Belum masuk ke akun.');
    }

    final result = await _deletionService.deleteAccount(
      accountId: current.accountId,
      deletedAtIsoUtc: _clock.nowIsoUtc(),
    );
    if (result is AccountDeletionSuccess) {
      await _authClient.signOut();
      await _sessionStore.clearSession();
    }
    return result;
  }
}

final localSessionStoreProvider = Provider<LocalSessionStore>(
  (ref) => createPlatformSessionStore(),
);

final authClientProvider = Provider<AuthClient>((ref) {
  final config = ref.watch(serverConfigProvider);
  if (config.useLocalDemoAccount) {
    return LocalDemoAuthClient();
  }
  return createSupabaseAuthClient(
    Supabase.instance.client,
    googleWebClientId: config.googleWebClientId,
  );
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  final db = ref.watch(databaseProvider);
  final config = ref.watch(serverConfigProvider);
  final deletionService = config.useLocalDemoAccount
      ? LocalAccountDeletionService(db)
      : SupabaseAccountDeletionService(Supabase.instance.client);
  return AccountRepository(
    db: db,
    authClient: ref.watch(authClientProvider),
    sessionStore: ref.watch(localSessionStoreProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    deletionService: deletionService,
  );
});
