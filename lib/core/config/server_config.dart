import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Server endpoints injected at build/run time via `--dart-define`.
class ServerConfig {
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String powerSyncUrl;

  /// True when running a debug/profile build without configured server URLs,
  /// allowing the app to run completely locally with a demo account.
  final bool useLocalDemoAccount;

  const ServerConfig({
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.powerSyncUrl,
    required this.useLocalDemoAccount,
  });

  bool get hasServerEndpoints =>
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      powerSyncUrl.isNotEmpty;

  /// Resolves configuration from compile-time `--dart-define` values.
  ///
  /// - In release builds, missing server URLs or anon key are rejected with a
  ///   [StateError].
  /// - In debug/profile builds without server endpoints, [useLocalDemoAccount]
  ///   is set to `true` so development works completely offline.
  factory ServerConfig.resolve({
    required String supabaseUrl,
    required String supabaseAnonKey,
    required String powerSyncUrl,
    required bool isReleaseMode,
  }) {
    final trimmedSupabaseUrl = supabaseUrl.trim();
    final trimmedAnonKey = supabaseAnonKey.trim();
    final trimmedPowerSyncUrl = powerSyncUrl.trim();

    final hasAll = trimmedSupabaseUrl.isNotEmpty &&
        trimmedAnonKey.isNotEmpty &&
        trimmedPowerSyncUrl.isNotEmpty;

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
      useLocalDemoAccount: !hasAll,
    );
  }

  /// Reads `--dart-define` environment values for the current build mode.
  factory ServerConfig.fromEnvironment({bool? isReleaseMode}) {
    const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
    const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
    const powerSyncUrl = String.fromEnvironment('POWERSYNC_URL');

    return ServerConfig.resolve(
      supabaseUrl: supabaseUrl,
      supabaseAnonKey: supabaseAnonKey,
      powerSyncUrl: powerSyncUrl,
      isReleaseMode: isReleaseMode ?? kReleaseMode,
    );
  }
}

final serverConfigProvider = Provider<ServerConfig>(
  (ref) => ServerConfig.fromEnvironment(),
);
