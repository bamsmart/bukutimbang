import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAccountRepository implements AccountRepository {
  AuthSignInResult nextSignIn;
  BackupLinkResult nextBackupLink = const BackupLinkSuccess('cadangan@gmail.com');
  int pendingUploads;
  UserSession? _session;
  final List<DeviceRecord> _devices = [];

  _FakeAccountRepository({
    required this.nextSignIn,
    this.pendingUploads = 0,
    UserSession? initialSession,
  }) : _session = initialSession;

  @override
  Future<String> getOrCreateDeviceCode() async => 'T3ST';

  @override
  Future<String> getOrCreateDeviceId() async => 'dev-1';

  @override
  Future<({AuthSignInResult result, UserSession? session})>
  signInWithGoogle() async {
    final result = nextSignIn;
    if (result is! AuthSignInSuccess) {
      return (result: result, session: null);
    }
    _session = UserSession(
      accountId: result.accountId,
      name: result.name,
      deviceId: 'dev-1',
      deviceCode: 'T3ST',
      signedInAt: '2026-12-01T08:00:00.000Z',
      backupGoogleEmail: result.backupGoogleEmail,
      consentVersion: currentConsentVersion,
      consentAcceptedAt: '2026-12-01T08:00:00.000Z',
    );
    _devices
      ..clear()
      ..add(
        DeviceRecord(
          id: 'dev-1',
          accountId: result.accountId,
          deviceCode: 'T3ST',
          deviceName: 'Pixel Test',
        ),
      );
    return (result: result, session: _session);
  }

  @override
  Future<UserSession?> restoreSession() async => _session;

  @override
  Future<UserSession> selectMode(AppMode mode) async {
    _session = _session!.copyWith(activeMode: mode);
    return _session!;
  }

  @override
  Future<int> pendingUploadCount() async => pendingUploads;

  @override
  Future<void> signOut({bool force = false}) async {
    if (!force && pendingUploads > 0) {
      throw UnsyncedChangesException(pendingUploads);
    }
    _session = null;
  }

  @override
  Future<List<DeviceRecord>> listDevices(String accountId) async =>
      List.unmodifiable(_devices);

  @override
  Future<void> revokeDevice(String deviceId) async {
    for (var i = 0; i < _devices.length; i++) {
      final d = _devices[i];
      if (d.id == deviceId) {
        _devices[i] = DeviceRecord(
          id: d.id,
          accountId: d.accountId,
          deviceCode: d.deviceCode,
          deviceName: d.deviceName,
          revokedAt: '2026-12-02T08:00:00.000Z',
        );
      }
    }
    if (_session?.deviceId == deviceId) {
      _session = _session!.copyWith(isDeviceRevoked: true);
    }
  }

  @override
  Future<bool> accountHasData(String accountId) async => false;

  @override
  Future<({BackupLinkResult result, UserSession? session})>
  linkBackupGoogleAccount({String? candidateBackupAccountId}) async {
    final result = nextBackupLink;
    if (result is BackupLinkSuccess && _session != null) {
      _session = _session!.copyWith(backupGoogleEmail: result.backupEmail);
    }
    return (result: result, session: _session);
  }

  @override
  Future<UserSession> acceptConsent(String version) async {
    _session = _session!.copyWith(
      consentVersion: version,
      consentAcceptedAt: '2026-12-01T08:00:00.000Z',
    );
    return _session!;
  }

  @override
  Future<AccountDeletionSummary> loadDeletionSummary(String accountId) async {
    return const AccountDeletionSummary();
  }

  @override
  Future<AccountDeletionResult> deleteAccount({required bool isOnline}) async {
    if (!isOnline) return const AccountDeletionOfflineRejected();
    _session = null;
    return const AccountDeletionSuccess();
  }
}

void main() {
  Widget buildTestApp({
    required _FakeAccountRepository repo,
    required FixedClock clock,
    UserSession? initialSession,
    String? pendingInviteRoute,
  }) {
    return ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(clock),
        accountRepositoryProvider.overrideWithValue(repo),
        pendingInviteRouteProvider.overrideWithValue(pendingInviteRoute),
        sessionControllerProvider.overrideWith(
          () => SessionController(initialSession: initialSession),
        ),
      ],
      child: const BukuTimbangApp(),
    );
  }

  group('UC-01-T2: Sign-In and Role Picker', () {
    testWidgets(
      'handles sign-in cancel, failure, and success -> role picker -> collector',
      (tester) async {
        final clock = FixedClock(DateTime.utc(2026, 12, 1, 8, 0, 0));
        final repo = _FakeAccountRepository(
          nextSignIn: const AuthSignInCancelled(),
        );

        await tester.pumpWidget(buildTestApp(repo: repo, clock: clock));
        await tester.pumpAndSettle();

        // Cancelled sign-in keeps user on SignInScreen with message + retry.
        await tester.tap(find.byKey(const Key('sign_in_google_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sign_in_error_message')), findsOneWidget);
        expect(find.text('Coba lagi'), findsOneWidget);

        // Failed sign-in keeps user on SignInScreen with failure message.
        repo.nextSignIn = const AuthSignInFailure('network error');
        await tester.tap(find.byKey(const Key('sign_in_google_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sign_in_error_message')), findsOneWidget);

        // Successful sign-in routes to RolePickerScreen.
        repo.nextSignIn = const AuthSignInSuccess(
          accountId: 'acc-ui-1',
          name: 'Pak Roni',
        );
        await tester.tap(find.byKey(const Key('sign_in_google_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('role_collector_button')), findsOneWidget);
        expect(find.byKey(const Key('role_owner_button')), findsOneWidget);
        expect(find.byKey(const Key('role_worker_button')), findsOneWidget);

        // Selecting "Saya pengepul" opens collector home (K1).
        await tester.tap(find.byKey(const Key('role_collector_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('collector_home_screen')), findsOneWidget);
      },
    );
  });

  group('UC-01-T3: Initial routing states (including offline)', () {
    test(
      'resolveSessionRedirect covers signed-out, no-role, last-mode, invite, and revoked',
      () {
        expect(
          resolveSessionRedirect(session: null, currentLocation: initialRoute),
          signInRoute,
        );

        const noRole = UserSession(
          accountId: 'a1',
          name: 'A',
          deviceId: 'd1',
          deviceCode: 'ABCD',
          signedInAt: '2026-12-01T08:00:00Z',
          consentVersion: currentConsentVersion,
        );
        expect(
          resolveSessionRedirect(
            session: noRole,
            currentLocation: initialRoute,
          ),
          rolePickerRoute,
        );
        expect(
          resolveSessionRedirect(
            session: noRole,
            currentLocation: initialRoute,
            pendingInviteRoute: '/worker',
          ),
          '/worker',
        );

        final withMode = noRole.copyWith(activeMode: AppMode.owner);
        expect(
          resolveSessionRedirect(
            session: withMode,
            currentLocation: initialRoute,
          ),
          ownerHomeRoute,
        );

        final revoked = withMode.copyWith(isDeviceRevoked: true);
        expect(
          resolveSessionRedirect(
            session: revoked,
            currentLocation: ownerHomeRoute,
          ),
          signInRoute,
        );
      },
    );

    testWidgets('K2: opens straight into last mode offline when session exists', (
      tester,
    ) async {
      final clock = FixedClock(DateTime.utc(2026, 12, 1, 8, 0, 0));
      const saved = UserSession(
        accountId: 'acc-offline',
        name: 'Bu Lina',
        deviceId: 'dev-offline',
        deviceCode: 'OFF1',
        activeMode: AppMode.owner,
        signedInAt: '2026-12-01T08:00:00Z',
        consentVersion: currentConsentVersion,
      );
      final repo = _FakeAccountRepository(
        nextSignIn: const AuthSignInCancelled(),
        initialSession: saved,
      );

      await tester.pumpWidget(
        buildTestApp(repo: repo, clock: clock, initialSession: saved),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('owner_home_screen')), findsOneWidget);
    });
  });

  group(
    'UC-01-T4, T6, T7: Profile, unsynced warning, devices, and backup account',
    () {
      testWidgets(
        'K3: shows unsynced count warning on sign-out, links backup, and lists devices',
        (tester) async {
          final clock = FixedClock(DateTime.utc(2026, 12, 1, 8, 0, 0));
          final repo = _FakeAccountRepository(
            nextSignIn: const AuthSignInSuccess(
              accountId: 'acc-prof',
              name: 'Pak Slamet',
            ),
            pendingUploads: 3,
          );

          await tester.pumpWidget(buildTestApp(repo: repo, clock: clock));
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const Key('sign_in_google_button')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('role_collector_button')));
          await tester.pumpAndSettle();

          // Advance clock by 8 days so 7-day backup reminder banner appears.
          clock.advance(const Duration(days: 8));

          // Open profile screen.
          await tester.tap(find.byKey(const Key('open_profile_button')));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('backup_reminder_banner')),
            findsOneWidget,
          );

          // Link backup Google account from profile.
          await tester.ensureVisible(
            find.byKey(const Key('link_backup_account_button')),
          );
          await tester.tap(find.byKey(const Key('link_backup_account_button')));
          await tester.pumpAndSettle();
          expect(find.textContaining('cadangan@gmail.com'), findsOneWidget);

          // Open devices screen and see current device.
          await tester.ensureVisible(
            find.byKey(const Key('open_devices_tile')),
          );
          await tester.tap(find.byKey(const Key('open_devices_tile')));
          await tester.pumpAndSettle();
          expect(find.textContaining('T3ST'), findsOneWidget);

          // Go back to Profile and attempt Sign Out with 3 unsynced rows.
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();

          await tester.ensureVisible(
            find.byKey(const Key('profile_sign_out_button')),
          );
          await tester.tap(find.byKey(const Key('profile_sign_out_button')));
          await tester.pumpAndSettle();

          // K3: Warning dialog must contain the exact number 3.
          expect(find.textContaining('3'), findsWidgets);
          expect(
            find.byKey(const Key('cancel_sign_out_button')),
            findsOneWidget,
          );

          // Confirm force sign-out returns to SignInScreen.
          await tester.tap(find.byKey(const Key('force_sign_out_button')));
          await tester.pumpAndSettle();
          expect(
            find.byKey(const Key('sign_in_google_button')),
            findsOneWidget,
          );
        },
      );
    },
  );
}
