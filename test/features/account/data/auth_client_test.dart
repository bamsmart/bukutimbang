import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/native_google_sign_in.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('NativeGoogleSignInService', () {
    test('is disabled when serverClientId is empty', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        const service = NativeGoogleSignInService(serverClientId: '  ');
        expect(service.isEnabled, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('is enabled on Android when serverClientId is configured', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        const service = NativeGoogleSignInService(
          serverClientId: '123456.apps.googleusercontent.com',
        );
        expect(service.isEnabled, isTrue);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    test('is disabled on non-Android platforms', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        const service = NativeGoogleSignInService(
          serverClientId: '123456.apps.googleusercontent.com',
        );
        expect(service.isEnabled, isFalse);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('SupabaseAuthClient native Google Sign-In flow', () {
    late SupabaseClient client;

    setUp(() {
      client = SupabaseClient(
        'https://example.supabase.co',
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.test',
      );
    });

    tearDown(() async {
      await client.dispose();
    });

    test('returns AuthSignInCancelled when native picker is dismissed', () async {
      final authClient = SupabaseAuthClient(
        client,
        googleWebClientId: '123456.apps.googleusercontent.com',
        nativeGoogleSignIn: () async => null,
      );

      final result = await authClient.signInWithGoogle();
      expect(result, isA<AuthSignInCancelled>());
    });

    test('returns AuthSignInFailure when native sign-in throws', () async {
      final authClient = SupabaseAuthClient(
        client,
        googleWebClientId: '123456.apps.googleusercontent.com',
        nativeGoogleSignIn: () async => throw StateError('SHA-1 tidak cocok'),
      );

      final result = await authClient.signInWithGoogle();
      expect(result, isA<AuthSignInFailure>());
      expect((result as AuthSignInFailure).message, contains('SHA-1'));
    });

    test('invokes native sign-out callback before Supabase sign-out', () async {
      var nativeSignOutCalled = false;
      final authClient = SupabaseAuthClient(
        client,
        googleWebClientId: '123456.apps.googleusercontent.com',
        nativeGoogleSignOut: () async {
          nativeSignOutCalled = true;
        },
      );

      await authClient.signOut();
      expect(nativeSignOutCalled, isTrue);
    });
  });
}
