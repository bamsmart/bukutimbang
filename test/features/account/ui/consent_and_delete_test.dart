import 'dart:io';

import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/local_session_store.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _StubConsentRepo implements AccountRepository {
  UserSession? _session;
  AccountDeletionSummary summary;

  _StubConsentRepo({
    required UserSession? initialSession,
    this.summary = const AccountDeletionSummary(),
  }) : _session = initialSession;

  @override
  Future<UserSession> acceptConsent(String version) async {
    _session = _session!.copyWith(
      consentVersion: version,
      consentAcceptedAt: '2026-12-28T08:00:00Z',
    );
    return _session!;
  }

  @override
  Future<AccountDeletionSummary> loadDeletionSummary(String accountId) async {
    return summary;
  }

  @override
  Future<AccountDeletionResult> deleteAccount({required bool isOnline}) async {
    if (!isOnline) return const AccountDeletionOfflineRejected();
    _session = null;
    return const AccountDeletionSuccess();
  }

  @override
  Future<void> signOut({bool force = false}) async {
    _session = null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubAuth implements AuthClient {
  @override
  Future<AuthSignInResult> signInWithGoogle() async => const AuthSignInSuccess(
    accountId: 'acc-del-1',
    name: 'Pak Tono',
  );

  @override
  Future<BackupLinkResult> linkBackupGoogleAccount() async =>
      const BackupLinkCancelled();

  @override
  Future<void> signOut() async {}

  @override
  AuthSignInSuccess? currentAuthenticatedUser() => null;

  @override
  Stream<AuthSignInSuccess> get authStateSignIns =>
      const Stream<AuthSignInSuccess>.empty();
}

void main() {
  group('UC-03-T1 & K1: Consent version routing and UI', () {
    test('skips consent for same version and re-prompts for newer version', () {
      const sessionV1 = UserSession(
        accountId: 'a1',
        name: 'Pak Adi',
        deviceId: 'd1',
        deviceCode: 'C0N1',
        activeMode: AppMode.collector,
        signedInAt: '2026-12-01T08:00:00Z',
        consentVersion: '1.0',
      );

      // Same version -> goes straight to collector home.
      expect(
        resolveSessionRedirect(
          session: sessionV1,
          currentLocation: initialRoute,
          requiredConsentVersion: '1.0',
        ),
        collectorHomeRoute,
      );

      // K1: Newer version -> shows consent screen again!
      expect(
        resolveSessionRedirect(
          session: sessionV1,
          currentLocation: initialRoute,
          requiredConsentVersion: '2.0',
        ),
        consentRoute,
      );
    });

    testWidgets(
      'K1: newer consent version displays ConsentScreen; decline shows sign-out; agree proceeds',
      (tester) async {
        const sessionV1 = UserSession(
          accountId: 'a1',
          name: 'Pak Adi',
          deviceId: 'd1',
          deviceCode: 'C0N1',
          activeMode: AppMode.collector,
          signedInAt: '2026-12-01T08:00:00Z',
          consentVersion: '1.0',
        );
        final repo = _StubConsentRepo(initialSession: sessionV1);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountRepositoryProvider.overrideWithValue(repo),
              requiredConsentVersionProvider.overrideWithValue('2.0'),
              sessionControllerProvider.overrideWith(
                () => SessionController(initialSession: sessionV1),
              ),
            ],
            child: const BukuTimbangApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('consent_agree_button')), findsOneWidget);

        // Declining shows explanation & sign-out button.
        await tester.ensureVisible(
          find.byKey(const Key('consent_decline_button')),
        );
        await tester.tap(find.byKey(const Key('consent_decline_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('consent_declined_banner')), findsOneWidget);
        expect(
          find.byKey(const Key('consent_sign_out_button')),
          findsOneWidget,
        );

        // Agreeing saves version 2.0 and enters collector home.
        await tester.ensureVisible(
          find.byKey(const Key('consent_agree_button')),
        );
        await tester.tap(find.byKey(const Key('consent_agree_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('collector_home_screen')), findsOneWidget);
      },
    );
  });

  group('UC-03-T2 & K2: Account deletion preserves collector receipts without phone', () {
    late Directory tempDir;
    late PowerSyncDatabase db;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('bukutimbang_del_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'del.db'));
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('K2: deleting account clears personal data & anggota phone while nota remains readable', () async {
      final clock = FixedClock(DateTime.utc(2026, 12, 28, 9, 0, 0));
      final repo = AccountRepository(
        db: db,
        authClient: _StubAuth(),
        sessionStore: InMemorySessionStore(),
        clock: clock,
        idGenerator: SequenceIdGenerator(),
        generateCode: () => 'DEL1',
      );

      await repo.signInWithGoogle();
      await repo.acceptConsent('1.0');

      // Verify consent persisted on `akun`.
      final akunBefore = await db.get(
        'SELECT persetujuan_versi, persetujuan_pada FROM akun WHERE id = ?',
        ['acc-del-1'],
      );
      expect(akunBefore['persetujuan_versi'], '1.0');
      expect(akunBefore['persetujuan_pada'], isNotNull);

      // Collector has an `anggota` linked to this account + a locked `nota`.
      await db.execute(
        '''
        INSERT INTO anggota (
          id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, nomor_wa,
          akun_id, status_undangan, keadaan_utang, aktif
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          'mem-1',
          clock.nowIsoUtc(),
          'collector-1',
          'COL1',
          'biz-1',
          'Pak Tono',
          '081299998888',
          'acc-del-1',
          'aktif',
          'normal',
          1,
        ],
      );
      await db.execute(
        '''
        INSERT INTO nota (
          id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, sesi_id,
          anggota_id, nomor, status, total_netto_gram, penyesuaian,
          total_nilai, nota_akar_id
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          'nota-1',
          clock.nowIsoUtc(),
          'collector-1',
          'COL1',
          'biz-1',
          'ses-1',
          'mem-1',
          'COL1-0001',
          'terkunci',
          50000,
          0,
          700000,
          'nota-1',
        ],
      );

      // Offline deletion is rejected.
      final offlineResult = await repo.deleteAccount(isOnline: false);
      expect(offlineResult, isA<AccountDeletionOfflineRejected>());

      // Online deletion succeeds.
      final onlineResult = await repo.deleteAccount(isOnline: true);
      expect(onlineResult, isA<AccountDeletionSuccess>());

      // Personal data in `akun` cleared & `dihapus_pada` set.
      final akunAfter = await db.get(
        'SELECT nama, nomor_wa, dihapus_pada FROM akun WHERE id = ?',
        ['acc-del-1'],
      );
      expect(akunAfter['nama'], 'Akun dihapus');
      expect(akunAfter['nomor_wa'], isNull);
      expect(akunAfter['dihapus_pada'], isNotNull);

      // K2: Collector's `nota` is still readable, and `anggota.nomor_wa` is NULL!
      final notaAfter = await db.get(
        '''
        SELECT n.nomor, n.total_nilai, a.nomor_wa
        FROM nota n
        JOIN anggota a ON a.id = n.anggota_id
        WHERE n.id = ?
        ''',
        ['nota-1'],
      );
      expect(notaAfter['nomor'], 'COL1-0001');
      expect(notaAfter['total_nilai'], 700000);
      expect(notaAfter['nomor_wa'], isNull);
    });
  });

  group('UC-03-T3: DeleteAccountScreen keyword HAPUS & offline check', () {
    testWidgets('button activates only after typing exact HAPUS; rejects when offline', (
      tester,
    ) async {
      const session = UserSession(
        accountId: 'acc-1',
        name: 'Pak Budi',
        deviceId: 'd1',
        deviceCode: 'DEL9',
        activeMode: AppMode.collector,
        signedInAt: '2026-12-01T08:00:00Z',
        consentVersion: currentConsentVersion,
      );
      final repo = _StubConsentRepo(
        initialSession: session,
        summary: const AccountDeletionSummary(
          activeTenancyCount: 1,
          activeDebtCount: 2,
        ),
      );

      var online = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountRepositoryProvider.overrideWithValue(repo),
            isOnlineProvider.overrideWith((ref) => online),
            sessionControllerProvider.overrideWith(
              () => SessionController(initialSession: session),
            ),
          ],
          child: const BukuTimbangApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Navigate Collector Home -> Profile -> Delete Account.
      await tester.tap(find.byKey(const Key('open_profile_button')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('open_delete_account_tile')),
      );
      await tester.tap(find.byKey(const Key('open_delete_account_tile')));
      await tester.pumpAndSettle();

      // Active obligations warning is displayed.
      expect(find.byKey(const Key('delete_obligations_warning')), findsOneWidget);

      // Confirm button is disabled initially.
      FilledButton confirmBtn() => tester.widget<FilledButton>(
        find.byKey(const Key('delete_account_confirm_button')),
      );
      expect(confirmBtn().onPressed, isNull);

      // Typing partial or lowercase does NOT enable the button.
      await tester.enterText(
        find.byKey(const Key('delete_account_keyword_field')),
        'hapus',
      );
      await tester.pumpAndSettle();
      expect(confirmBtn().onPressed, isNull);

      // Typing exact HAPUS enables the button.
      await tester.enterText(
        find.byKey(const Key('delete_account_keyword_field')),
        'HAPUS',
      );
      await tester.pumpAndSettle();
      expect(confirmBtn().onPressed, isNotNull);

      // Offline attempt shows offline error message.
      await tester.ensureVisible(
        find.byKey(const Key('delete_account_confirm_button')),
      );
      await tester.tap(find.byKey(const Key('delete_account_confirm_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('delete_account_error')), findsOneWidget);
    });
  });
}
