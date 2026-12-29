import 'package:bukutimbang/core/config/server_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ServerConfig.resolve', () {
    test('uses local demo account in debug build when server URLs are empty', () {
      final config = ServerConfig.resolve(
        supabaseUrl: '',
        supabaseAnonKey: '',
        powerSyncUrl: '',
        isReleaseMode: false,
      );

      expect(config.hasServerEndpoints, isFalse);
      expect(config.useLocalDemoAccount, isTrue);
    });

    test('rejects empty server URLs in release build', () {
      expect(
        () => ServerConfig.resolve(
          supabaseUrl: '',
          supabaseAnonKey: '',
          powerSyncUrl: '',
          isReleaseMode: true,
        ),
        throwsStateError,
      );

      expect(
        () => ServerConfig.resolve(
          supabaseUrl: 'https://example.supabase.co',
          supabaseAnonKey: 'anon-key',
          powerSyncUrl: '',
          isReleaseMode: true,
        ),
        throwsStateError,
      );
    });

    test('accepts complete endpoints in release and debug builds', () {
      final config = ServerConfig.resolve(
        supabaseUrl: 'https://example.supabase.co',
        supabaseAnonKey: 'anon-key',
        powerSyncUrl: 'https://example.powersync.journeyapps.com',
        isReleaseMode: true,
      );

      expect(config.hasServerEndpoints, isTrue);
      expect(config.useLocalDemoAccount, isFalse);
      expect(config.supabaseUrl, 'https://example.supabase.co');
      expect(config.powerSyncUrl, 'https://example.powersync.journeyapps.com');
    });
  });
}
