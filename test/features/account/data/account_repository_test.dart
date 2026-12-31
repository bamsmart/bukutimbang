import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/local_session_store.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FakeAuthClient implements AuthClient {
  AuthSignInResult nextSignIn;
  BackupLinkResult nextBackupLink;
  AuthSignInSuccess? currentUser;
  int signOutCalls = 0;

  _FakeAuthClient({
    required this.nextSignIn,
    this.nextBackupLink = const BackupLinkSuccess('cadangan@gmail.com'),
    this.currentUser,
  });

  @override
  Future<AuthSignInResult> signInWithGoogle() async => nextSignIn;

  @override
  Future<BackupLinkResult> linkBackupGoogleAccount() async => nextBackupLink;

  @override
  Future<void> signOut() async {
    signOutCalls++;
    currentUser = null;
  }

  @override
  AuthSignInSuccess? currentAuthenticatedUser() => currentUser;

  @override
  Stream<AuthSignInSuccess> get authStateSignIns =>
      const Stream<AuthSignInSuccess>.empty();
}

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late FileSessionStore sessionStore;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_account_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'account.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 1, 8, 0, 0));
    idGen = SequenceIdGenerator();
    sessionStore = FileSessionStore(resolveDirectory: () async => tempDir.path);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('K1: sign-in saves akun & perangkat and keeps kode_hp across restarts', () async {
    var codeCounter = 0;
    String fakeCode() {
      codeCounter++;
      return codeCounter == 1 ? 'K7QD' : 'ZZZZ';
    }

    final auth = _FakeAuthClient(
      nextSignIn: const AuthSignInSuccess(
        accountId: 'acc-001',
        name: 'Pak Hendra',
        email: 'hendra@gmail.com',
      ),
    );

    final repo = AccountRepository(
      db: db,
      authClient: auth,
      sessionStore: sessionStore,
      clock: clock,
      idGenerator: idGen,
      generateCode: fakeCode,
      deviceName: 'Samsung A15',
    );

    final outcome = await repo.signInWithGoogle();
    expect(outcome.result, isA<AuthSignInSuccess>());
    expect(outcome.session, isNotNull);
    expect(outcome.session!.deviceCode, 'K7QD');

    final akunRow = await db.get('SELECT * FROM akun WHERE id = ?', ['acc-001']);
    expect(akunRow['nama'], 'Pak Hendra');
    expect(akunRow['kode_hp'], 'K7QD');

    final perangkatRow = await db.get(
      'SELECT * FROM perangkat WHERE akun_id = ?',
      ['acc-001'],
    );
    expect(perangkatRow['kode_hp'], 'K7QD');
    expect(perangkatRow['nama_hp'], 'Samsung A15');

    // Simulate app restart with a new repository instance: kode_hp stays K7QD.
    final restartedRepo = AccountRepository(
      db: db,
      authClient: auth,
      sessionStore: sessionStore,
      clock: clock,
      idGenerator: idGen,
      generateCode: fakeCode,
    );
    final codeAfterRestart = await restartedRepo.getOrCreateDeviceCode();
    expect(codeAfterRestart, 'K7QD');
    expect(codeCounter, 1);
  });

  test('K2: restores last chosen mode offline after restart', () async {
    final auth = _FakeAuthClient(
      nextSignIn: const AuthSignInSuccess(
        accountId: 'acc-002',
        name: 'Bu Sari',
      ),
    );
    final repo = AccountRepository(
      db: db,
      authClient: auth,
      sessionStore: sessionStore,
      clock: clock,
      idGenerator: idGen,
      generateCode: () => 'M4NP',
    );

    await repo.signInWithGoogle();
    await repo.selectMode(AppMode.owner);

    final restored = await repo.restoreSession();
    expect(restored, isNotNull);
    expect(restored!.activeMode, AppMode.owner);
    expect(restored.isDeviceRevoked, isFalse);
  });

  test('K3: sign-out throws UnsyncedChangesException with exact count unless forced', () async {
    final auth = _FakeAuthClient(
      nextSignIn: const AuthSignInSuccess(
        accountId: 'acc-003',
        name: 'Pak Joko',
      ),
    );
    final repo = AccountRepository(
      db: db,
      authClient: auth,
      sessionStore: sessionStore,
      clock: clock,
      idGenerator: idGen,
      generateCode: () => 'P8RT',
    );

    await repo.signInWithGoogle();
    // Sign-in wrote 2 synced rows (akun + perangkat); write 1 more so total is 3.
    await db.execute(
      '''
      INSERT INTO bisnis (
        id, dibuat_pada, dibuat_oleh, kode_hp, nama, komoditas,
        pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'biz-001',
        clock.nowIsoUtc(),
        'acc-003',
        'P8RT',
        'UD Maju',
        'karet',
        'acc-003',
        0,
        1,
      ],
    );

    final pending = await repo.pendingUploadCount();
    expect(pending, 3);

    await expectLater(
      repo.signOut(),
      throwsA(
        isA<UnsyncedChangesException>().having(
          (e) => e.pendingCount,
          'pendingCount',
          3,
        ),
      ),
    );

    // Force sign-out succeeds.
    await repo.signOut(force: true);
    expect(await repo.restoreSession(), isNull);
    expect(auth.signOutCalls, 1);
  });

  test('K4: revoking a device sets dikeluarkan_pada and flags session revoked', () async {
    final auth = _FakeAuthClient(
      nextSignIn: const AuthSignInSuccess(
        accountId: 'acc-004',
        name: 'Pak Dedi',
      ),
    );
    final repo = AccountRepository(
      db: db,
      authClient: auth,
      sessionStore: sessionStore,
      clock: clock,
      idGenerator: idGen,
      generateCode: () => 'D3V1',
    );

    final signIn = await repo.signInWithGoogle();
    final deviceId = signIn.session!.deviceId;

    clock.advance(const Duration(hours: 2));
    await repo.revokeDevice(deviceId);

    final devices = await repo.listDevices('acc-004');
    expect(devices.single.isRevoked, isTrue);

    final restored = await repo.restoreSession();
    expect(restored!.isDeviceRevoked, isTrue);
  });

  test('K5 & T7: backup Google account linking, data-conflict rejection, and 7-day reminder', () async {
    final auth = _FakeAuthClient(
      nextSignIn: const AuthSignInSuccess(
        accountId: 'acc-main',
        name: 'Pak Ahmad',
        email: 'ahmad@gmail.com',
      ),
      nextBackupLink: const BackupLinkSuccess('ahmad.backup@gmail.com'),
    );
    final repo = AccountRepository(
      db: db,
      authClient: auth,
      sessionStore: sessionStore,
      clock: clock,
      idGenerator: idGen,
      generateCode: () => 'B4KP',
    );

    final initial = await repo.signInWithGoogle();
    expect(
      initial.session!.shouldRemindBackupAccount(
        DateTime.utc(2026, 12, 7, 7, 59, 0),
      ),
      isFalse,
    );
    expect(
      initial.session!.shouldRemindBackupAccount(
        DateTime.utc(2026, 12, 8, 8, 0, 0),
      ),
      isTrue,
    );

    // Create existing business on another account -> linking must be rejected.
    await db.execute(
      '''
      INSERT INTO bisnis (
        id, dibuat_pada, dibuat_oleh, kode_hp, nama, komoditas,
        pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'biz-other',
        clock.nowIsoUtc(),
        'acc-other-with-data',
        'OTHR',
        'Lapak Lain',
        'sawit',
        'acc-other-with-data',
        0,
        0,
      ],
    );

    final rejected = await repo.linkBackupGoogleAccount(
      candidateBackupAccountId: 'acc-other-with-data',
    );
    expect(rejected.result, isA<BackupLinkRejectedHasData>());

    // Linking a clean backup account succeeds.
    final linked = await repo.linkBackupGoogleAccount(
      candidateBackupAccountId: 'acc-clean-backup',
    );
    expect(linked.result, isA<BackupLinkSuccess>());
    expect(linked.session!.backupGoogleEmail, 'ahmad.backup@gmail.com');
    expect(
      linked.session!.shouldRemindBackupAccount(DateTime.utc(2026, 12, 20)),
      isFalse,
    );

    // K5: Signing in via backup Google account resolves the same accountId
    // and therefore sees the same business and plots.
    await db.execute(
      '''
      INSERT INTO bisnis (
        id, dibuat_pada, dibuat_oleh, kode_hp, nama, komoditas,
        pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        'biz-main',
        clock.nowIsoUtc(),
        'acc-main',
        'B4KP',
        'Lapak Ahmad',
        'karet',
        'acc-main',
        0,
        0,
      ],
    );
    await repo.signOut(force: true);

    auth.nextSignIn = const AuthSignInSuccess(
      accountId: 'acc-main',
      name: 'Pak Ahmad',
      email: 'ahmad.backup@gmail.com',
      backupGoogleEmail: 'ahmad.backup@gmail.com',
    );
    final backupSignIn = await repo.signInWithGoogle();
    expect(backupSignIn.session!.accountId, 'acc-main');

    final businesses = await db.getAll(
      'SELECT nama FROM bisnis WHERE pemilik_akun_id = ?',
      [backupSignIn.session!.accountId],
    );
    expect(businesses.single['nama'], 'Lapak Ahmad');
  });

  test('restoreSession adopts active OAuth user after Web redirect', () async {
    final auth = _FakeAuthClient(
      nextSignIn: const AuthSignInCancelled(),
      currentUser: const AuthSignInSuccess(
        accountId: 'acc-web-001',
        name: 'Pak Roni',
        email: 'roni@gmail.com',
      ),
    );
    final repo = AccountRepository(
      db: db,
      authClient: auth,
      sessionStore: sessionStore,
      clock: clock,
      idGenerator: idGen,
      generateCode: () => 'W3B1',
    );

    final restored = await repo.restoreSession();
    expect(restored, isNotNull);
    expect(restored!.accountId, 'acc-web-001');
    expect(restored.name, 'Pak Roni');
    expect(restored.deviceCode, 'W3B1');

    final akunRow = await db.get('SELECT nama FROM akun WHERE id = ?', [
      'acc-web-001',
    ]);
    expect(akunRow['nama'], 'Pak Roni');
  });
}
