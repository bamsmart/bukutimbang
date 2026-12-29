import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Holds the active [UserSession] (or `null` when signed out) and exposes
/// account actions for UI widgets.
class SessionController extends Notifier<UserSession?> {
  final UserSession? initialSession;

  SessionController({this.initialSession});

  @override
  UserSession? build() => initialSession;

  AccountRepository get _repo => ref.read(accountRepositoryProvider);

  Future<UserSession?> restore() async {
    final restored = await _repo.restoreSession();
    state = restored;
    return restored;
  }

  Future<AuthSignInResult> signInWithGoogle() async {
    final outcome = await _repo.signInWithGoogle();
    if (outcome.session != null) {
      state = outcome.session;
    }
    return outcome.result;
  }

  Future<void> selectMode(AppMode mode) async {
    final updated = await _repo.selectMode(mode);
    state = updated;
  }

  Future<int> pendingUploadCount() => _repo.pendingUploadCount();

  Future<void> signOut({bool force = false}) async {
    await _repo.signOut(force: force);
    state = null;
  }

  Future<List<DeviceRecord>> listDevices() async {
    final current = state;
    if (current == null) return const [];
    return _repo.listDevices(current.accountId);
  }

  Future<void> revokeDevice(String deviceId) async {
    await _repo.revokeDevice(deviceId);
    final current = state;
    if (current != null && current.deviceId == deviceId) {
      state = current.copyWith(isDeviceRevoked: true);
    }
  }

  Future<BackupLinkResult> linkBackupGoogleAccount({
    String? candidateBackupAccountId,
  }) async {
    final outcome = await _repo.linkBackupGoogleAccount(
      candidateBackupAccountId: candidateBackupAccountId,
    );
    if (outcome.session != null) {
      state = outcome.session;
    }
    return outcome.result;
  }

  Future<void> acceptConsent({String version = currentConsentVersion}) async {
    final updated = await _repo.acceptConsent(version);
    state = updated;
  }

  Future<AccountDeletionSummary> loadDeletionSummary() async {
    final current = state;
    if (current == null) return const AccountDeletionSummary();
    return _repo.loadDeletionSummary(current.accountId);
  }

  Future<AccountDeletionResult> deleteAccount({required bool isOnline}) async {
    final result = await _repo.deleteAccount(isOnline: isOnline);
    if (result is AccountDeletionSuccess) {
      state = null;
    }
    return result;
  }
}

final sessionControllerProvider =
    NotifierProvider<SessionController, UserSession?>(
      SessionController.new,
    );

/// Active consent version provider so tests can simulate a newer policy text.
final requiredConsentVersionProvider = Provider<String>(
  (ref) => currentConsentVersion,
);

/// Online status provider used by actions that require internet (e.g. account
/// deletion). Overridable in tests.
final isOnlineProvider = Provider<bool>((ref) => true);

/// Optional invite route captured when the app is opened from an invitation
/// deep link. When non-null after sign-in, routing skips the role picker.
final pendingInviteRouteProvider = Provider<String?>((ref) => null);
