import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Server endpoints injected at build/run time via `--dart-define`.
class ServerConfig {
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String powerSyncUrl;

  /// Google OAuth 2.0 Web Client ID (`GOOGLE_WEB_CLIENT_ID`).
  ///
  /// Required on Android when using native `google_sign_in` with Supabase
  /// `signInWithIdToken` so Google issues an ID token matching Supabase Auth.
  final String googleWebClientId;

  /// True when running a debug/profile build without configured Supabase
  /// credentials, allowing the app to run completely locally with a demo
  /// account.
  final bool useLocalDemoAccount;

  const ServerConfig({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.powerSyncUrl,
    required this.useLocalDemoAccount,
    this.googleWebClientId = '',
  });

  /// True when Supabase URL and anon/publishable key are configured so live
  /// Supabase Auth (Google login) can initialize.
  bool get hasSupabaseConfig =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// True when both Supabase and PowerSync endpoints are configured.
  bool get hasServerEndpoints => hasSupabaseConfig && powerSyncUrl.isNotEmpty;

  /// Resolves configuration from compile-time `--dart-define` values.
  ///
  /// - In release builds, missing server URLs or anon key are rejected with a
  ///   [StateError].
  /// - In debug/profile builds:
  ///   - If Supabase URL and anon key are present, live Supabase Auth is
  ///     enabled (`useLocalDemoAccount == false`) even if `POWERSYNC_URL` is
  ///     not yet set.
  ///   - If Supabase credentials are empty, [useLocalDemoAccount] is `true` so
  ///     development works completely offline.
  factory ServerConfig.resolve({
    required String supabaseUrl,
    required String supabaseAnonKey,
    required String powerSyncUrl,
    required bool isReleaseMode,
    String googleWebClientId = '',
  }) {
    final trimmedSupabaseUrl = supabaseUrl.trim();
    final trimmedAnonKey = supabaseAnonKey.trim();
    final trimmedPowerSyncUrl = powerSyncUrl.trim();
    final trimmedGoogleWebClientId = googleWebClientId.trim();

    final hasSupabase =
        trimmedSupabaseUrl.isNotEmpty && trimmedAnonKey.isNotEmpty;
    final hasAll = hasSupabase && trimmedPowerSyncUrl.isNotEmpty;

    if (!hasAll && isReleaseMode) {
      throw StateError(
        'Release builds require SUPABASE_URL, SUPABASE_ANON_KEY, and '
        'POWERSYNC_URL via --dart-define.',
      );
    }

    return ServerConfig(
      supabaseUrl: trimmedSupabaseUrl,
      supabaseAnonKey: trimmedAnonKey,
      powerSyncUrl: trimmedPowerSyncUrl,
      googleWebClientId: trimmedGoogleWebClientId,
      useLocalDemoAccount: !hasSupabase,
    );
  }

  /// Reads `--dart-define` environment values for the current build mode.
  factory ServerConfig.fromEnvironment({bool? isReleaseMode}) {
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const powerSyncUrl = String.fromEnvironment('POWERSYNC_URL');
    const googleWebClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

    return ServerConfig.resolve(
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      powerSyncUrl: powerSyncUrl,
      googleWebClientId: googleWebClientId,
      isReleaseMode: isReleaseMode ?? kReleaseMode,
    );
  }
}

final serverConfigProvider = Provider<ServerConfig>(
  (ref) => ServerConfig.fromEnvironment(),
);
