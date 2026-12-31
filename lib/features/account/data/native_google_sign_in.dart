import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Process-wide wrapper around `google_sign_in` v7 (`GoogleSignIn.instance`)
/// that enforces the single-initialization requirement and provides native
/// Google Account Picker tokens for Supabase `signInWithIdToken`.
class NativeGoogleSignInService {
  static Future<void>? _initFuture;
  static String? _initializedServerClientId;

  final String serverClientId;

  const NativeGoogleSignInService({required this.serverClientId});

  /// Returns true when native `authenticate()` is supported and configured.
  bool get isEnabled =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      serverClientId.trim().isNotEmpty;

  Future<void> _ensureInitialized() async {
    final trimmed = serverClientId.trim();
    if (trimmed.isEmpty) {
      throw StateError(
        'GOOGLE_WEB_CLIENT_ID belum diisi untuk login Google native.',
      );
    }
    if (_initFuture == null) {
      _initializedServerClientId = trimmed;
      _initFuture = GoogleSignIn.instance.initialize(
        serverClientId: trimmed,
      );
    } else if (_initializedServerClientId != trimmed) {
      // `GoogleSignIn.instance.initialize` must only be called once per process.
    }
    await _initFuture;
  }

  /// Opens the native Google Account Picker and returns the ID token.
  ///
  /// Returns `null` when the user cancels or dismisses the picker.
  Future<NativeGoogleTokens?> signIn() async {
    await _ensureInitialized();
    if (!GoogleSignIn.instance.supportsAuthenticate()) {
      throw UnsupportedError(
        'Platform ini tidak mendukung GoogleSignIn.authenticate().',
      );
    }
    try {
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw StateError(
          'Token Google (idToken) kosong. Pastikan GOOGLE_WEB_CLIENT_ID '
          'dan SHA-1 Android sudah terdaftar di Google Cloud Console.',
        );
      }
      return NativeGoogleTokens(idToken: idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }

  /// Signs out from the native Google session if it was initialized.
  Future<void> signOut() async {
    if (_initFuture == null) return;
    await _initFuture;
    await GoogleSignIn.instance.signOut();
  }
}

/// Builds a [SupabaseAuthClient] with native Android Google Account Picker
/// wired automatically whenever [googleWebClientId] is configured on Android;
/// uses Supabase OAuth redirect on Web or when [googleWebClientId] is omitted.
SupabaseAuthClient createSupabaseAuthClient(
  SupabaseClient supabaseClient, {
  String googleWebClientId = '',
}) {
  final nativeService = NativeGoogleSignInService(
    serverClientId: googleWebClientId,
  );
  final useNative = nativeService.isEnabled;
  return SupabaseAuthClient(
    supabaseClient,
    googleWebClientId: googleWebClientId,
    nativeGoogleSignIn: useNative ? nativeService.signIn : null,
    nativeGoogleSignOut: useNative ? nativeService.signOut : null,
  );
}
