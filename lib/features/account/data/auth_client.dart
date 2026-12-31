import 'dart:async';

import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Custom URL scheme callback registered in AndroidManifest.xml and Supabase
/// Dashboard Redirect URLs for OAuth and backup identity linking on Android.
const String androidOAuthRedirectUrl =
    'com.yubana.bukutimbang://login-callback/';

/// Tokens returned by a native Google Sign-In flow (e.g. Android Account
/// Picker) before exchanging them with Supabase Auth `signInWithIdToken`.
class NativeGoogleTokens {
  final String idToken;
  final String? accessToken;

  const NativeGoogleTokens({
    required this.idToken,
    this.accessToken,
  });
}

/// Callback invoked on native platforms to obtain Google OAuth ID/access tokens
/// without leaving the app. Returns `null` if the user cancels the picker.
typedef NativeGoogleSignInHandler = Future<NativeGoogleTokens?> Function();

/// Abstraction over Google authentication and identity linking so repositories
/// and UI can be tested cleanly without live network calls.
abstract interface class AuthClient {
  Future<AuthSignInResult> signInWithGoogle();

  Future<BackupLinkResult> linkBackupGoogleAccount();

  Future<void> signOut();

  /// Returns the currently authenticated remote user if a session already
  /// exists (for example, right after a Web OAuth redirect reloads the page).
  AuthSignInSuccess? currentAuthenticatedUser();

  /// Emits whenever an external OAuth/deep-link sign-in completes asynchronously.
  Stream<AuthSignInSuccess> get authStateSignIns;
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

  @override
  AuthSignInSuccess? currentAuthenticatedUser() => null;

  @override
  Stream<AuthSignInSuccess> get authStateSignIns =>
      const Stream<AuthSignInSuccess>.empty();
}

/// Supabase-backed Google authentication and manual identity linking client.
///
/// - On Android (when [nativeGoogleSignIn] is supplied): opens the native
///   Google Account Picker and exchanges the ID token via `signInWithIdToken`.
/// - On Flutter Web (or fallback): launches Supabase Google OAuth with the
///   appropriate redirect URL and recovers the session from the callback.
class SupabaseAuthClient implements AuthClient {
  final SupabaseClient _client;
  final String googleWebClientId;
  final NativeGoogleSignInHandler? _nativeGoogleSignIn;
  final Future<void> Function()? _nativeGoogleSignOut;
  final Duration _oauthTimeout;

  const SupabaseAuthClient(
    this._client, {
    this.googleWebClientId = '',
    NativeGoogleSignInHandler? nativeGoogleSignIn,
    Future<void> Function()? nativeGoogleSignOut,
    Duration oauthTimeout = const Duration(minutes: 2),
  }) : _nativeGoogleSignIn = nativeGoogleSignIn,
       _nativeGoogleSignOut = nativeGoogleSignOut,
       _oauthTimeout = oauthTimeout;

  static AuthSignInSuccess _mapUser(User user) {
    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final name =
        (metadata['full_name'] as String?) ??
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
  }

  String _resolveRedirectUrl() {
    if (kIsWeb) {
      return Uri.base.origin;
    }
    return androidOAuthRedirectUrl;
  }

  @override
  AuthSignInSuccess? currentAuthenticatedUser() {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return _mapUser(user);
  }

  @override
  Stream<AuthSignInSuccess> get authStateSignIns {
    return _client.auth.onAuthStateChange.asyncExpand((authState) async* {
      final user = authState.session?.user;
      if (user != null &&
          (authState.event == AuthChangeEvent.signedIn ||
              authState.event == AuthChangeEvent.initialSession ||
              authState.event == AuthChangeEvent.userUpdated)) {
        yield _mapUser(user);
      }
    });
  }

  @override
  Future<AuthSignInResult> signInWithGoogle() async {
    try {
      // Primary Android path: native Google Account Picker -> Supabase ID token.
      if (!kIsWeb && _nativeGoogleSignIn != null) {
        final tokens = await _nativeGoogleSignIn();
        if (tokens == null) {
          return const AuthSignInCancelled();
        }
        final response = await _client.auth.signInWithIdToken(
          provider: OAuthProvider.google,
          idToken: tokens.idToken,
          accessToken: tokens.accessToken,
        );
        final user = response.user ?? _client.auth.currentUser;
        if (user == null) {
          return const AuthSignInFailure(
            'Sesi pengguna tidak diterima dari Supabase.',
          );
        }
        return _mapUser(user);
      }

      // Web & OAuth deep-link path: subscribe BEFORE launching OAuth so the
      // callback event is never missed.
      final completer = Completer<AuthSignInResult>();
      late final StreamSubscription<AuthState> sub;
      sub = _client.auth.onAuthStateChange.listen(
        (authState) {
          final user = authState.session?.user;
          if (user != null &&
              (authState.event == AuthChangeEvent.signedIn ||
                  authState.event == AuthChangeEvent.tokenRefreshed) &&
              !completer.isCompleted) {
            completer.complete(_mapUser(user));
          }
        },
        onError: (Object error) {
          if (!completer.isCompleted) {
            completer.complete(AuthSignInFailure(error.toString()));
          }
        },
      );

      try {
        final launched = await _client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: _resolveRedirectUrl(),
          authScreenLaunchMode: kIsWeb
              ? LaunchMode.platformDefault
              : LaunchMode.externalApplication,
        );
        if (!launched) {
          return const AuthSignInCancelled();
        }

        // If already signed in immediately (e.g. cached/test), return at once.
        final immediateUser = _client.auth.currentUser;
        if (immediateUser != null && !completer.isCompleted) {
          return _mapUser(immediateUser);
        }

        return await completer.future.timeout(
          _oauthTimeout,
          onTimeout: () => const AuthSignInCancelled(),
        );
      } finally {
        await sub.cancel();
      }
    } on AuthException catch (e) {
      return AuthSignInFailure(e.message);
    } on Object catch (e) {
      return AuthSignInFailure(e.toString());
    }
  }

  @override
  Future<BackupLinkResult> linkBackupGoogleAccount() async {
    try {
      final previousCount =
          (_client.auth.currentUser?.identities ?? const <UserIdentity>[])
              .length;
      final completer = Completer<BackupLinkResult>();
      late final StreamSubscription<AuthState> sub;
      sub = _client.auth.onAuthStateChange.listen(
        (authState) {
          final user = authState.session?.user ?? _client.auth.currentUser;
          final identities = user?.identities ?? const <UserIdentity>[];
          if (identities.length > previousCount && !completer.isCompleted) {
            final backupEmail =
                (identities.last.identityData?['email'] as String?) ?? '';
            completer.complete(BackupLinkSuccess(backupEmail));
          }
        },
        onError: (Object error) {
          if (!completer.isCompleted) {
            completer.complete(BackupLinkFailure(error.toString()));
          }
        },
      );

      try {
        final launched = await _client.auth.linkIdentity(
          OAuthProvider.google,
          redirectTo: _resolveRedirectUrl(),
        );
        if (!launched) {
          return const BackupLinkCancelled();
        }
        final currentIdentities =
            _client.auth.currentUser?.identities ?? const <UserIdentity>[];
        if (currentIdentities.length > previousCount) {
          final backupEmail =
              (currentIdentities.last.identityData?['email'] as String?) ?? '';
          return BackupLinkSuccess(backupEmail);
        }
        return await completer.future.timeout(
          _oauthTimeout,
          onTimeout: () => const BackupLinkCancelled(),
        );
      } finally {
        await sub.cancel();
      }
    } on AuthException catch (e) {
      return BackupLinkFailure(e.message);
    } on Object catch (e) {
      return BackupLinkFailure(e.toString());
    }
  }

  @override
  Future<void> signOut() async {
    if (_nativeGoogleSignOut != null) {
      try {
        await _nativeGoogleSignOut();
      } catch (_) {
        // Ignore native Google sign-out errors so Supabase sign-out still runs.
      }
    }
    await _client.auth.signOut();
  }
}
