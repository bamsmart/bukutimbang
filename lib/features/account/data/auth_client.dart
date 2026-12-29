import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Abstraction over Google authentication and identity linking so repositories
/// and UI can be tested cleanly without live network calls.
abstract interface class AuthClient {
  Future<AuthSignInResult> signInWithGoogle();

  Future<BackupLinkResult> linkBackupGoogleAccount();

  Future<void> signOut();
}

/// Local demo auth client used in debug builds when no server endpoints are
/// configured via `--dart-define`.
class LocalDemoAuthClient implements AuthClient {
  static const String demoAccountId = '00000000-0000-4000-8000-00000000de01';
  static const String demoName = 'Pengguna Contoh';

  String? _linkedBackupEmail;

  @override
  Future<AuthSignInResult> signInWithGoogle() async {
    return AuthSignInSuccess(
      accountId: demoAccountId,
      name: demoName,
      email: 'contoh@bukutimbang.local',
      backupGoogleEmail: _linkedBackupEmail,
    );
  }

  @override
  Future<BackupLinkResult> linkBackupGoogleAccount() async {
    _linkedBackupEmail = 'cadangan@bukutimbang.local';
    return BackupLinkSuccess(_linkedBackupEmail!);
  }

  @override
  Future<void> signOut() async {}
}

/// Supabase-backed Google OAuth and manual identity linking client.
class SupabaseAuthClient implements AuthClient {
  final SupabaseClient _client;

  const SupabaseAuthClient(this._client);

  @override
  Future<AuthSignInResult> signInWithGoogle() async {
    try {
      final launched = await _client.auth.signInWithOAuth(OAuthProvider.google);
      if (!launched) {
        return const AuthSignInCancelled();
      }
      final user = _client.auth.currentUser;
      if (user == null) {
        return const AuthSignInCancelled();
      }
      final metadata = user.userMetadata ?? const <String, dynamic>{};
      final name = (metadata['full_name'] as String?) ??
          (metadata['name'] as String?) ??
          user.email ??
          'Pengguna';

      final identities = user.identities ?? const <UserIdentity>[];
      String? backupEmail;
      if (identities.length > 1) {
        backupEmail = identities[1].identityData?['email'] as String?;
      }

      return AuthSignInSuccess(
        accountId: user.id,
        name: name,
        email: user.email,
        backupGoogleEmail: backupEmail,
      );
    } on AuthException catch (e) {
      return AuthSignInFailure(e.message);
    } on Object catch (e) {
      return AuthSignInFailure(e.toString());
    }
  }

  @override
  Future<BackupLinkResult> linkBackupGoogleAccount() async {
    try {
      final launched = await _client.auth.linkIdentity(OAuthProvider.google);
      if (!launched) {
        return const BackupLinkCancelled();
      }
      final user = _client.auth.currentUser;
      final identities = user?.identities ?? const <UserIdentity>[];
      final backupEmail = identities.length > 1
          ? (identities.last.identityData?['email'] as String?) ?? ''
          : '';
      return BackupLinkSuccess(backupEmail);
    } on AuthException catch (e) {
      return BackupLinkFailure(e.message);
    } on Object catch (e) {
      return BackupLinkFailure(e.toString());
    }
  }

  @override
  Future<void> signOut() => _client.auth.signOut();
}
