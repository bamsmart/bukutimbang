import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/notifications/device_notification_service.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/platform/system_bars.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/local_session_store.dart';
import 'package:bukutimbang/features/account/data/native_google_sign_in.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Friendly release-mode fallback widget replacing Flutter's raw error box.
Widget _buildFriendlyErrorWidget(FlutterErrorDetails details) {
  final l10n = lookupAppLocalizations(const Locale('id'));
  return Material(
    color: AppTheme.backgroundColor,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.screenPadding),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppTheme.errorBackgroundColor,
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            border: Border.all(
              color: AppTheme.errorColor.withValues(alpha: 0.25),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppTheme.errorColor,
                  size: 32,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.friendlyErrorMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.errorColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keep decoded image cache bounded for 2–3 GB RAM Android phones.
  PaintingBinding.instance.imageCache
    ..maximumSize = kIsWeb ? 50 : 80
    ..maximumSizeBytes = (kIsWeb ? 20 : 32) << 20;
  await AppSystemBars.init();
  if (kReleaseMode) {
    ErrorWidget.builder = _buildFriendlyErrorWidget;
  }

  // Uncaught async errors end up here, mostly from a tapped action.
  PlatformDispatcher.instance.onError = (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    showActionFailedMessage();
    return true;
  };

  Intl.defaultLocale = 'id_ID';
  await initializeDateFormatting('id_ID');

  final serverConfig = ServerConfig.fromEnvironment();
  if (serverConfig.hasSupabaseConfig) {
    await Supabase.initialize(
      url: serverConfig.supabaseUrl,
      publishableKey: serverConfig.supabaseAnonKey,
    );
  }

  final localDatabase = await openLocalDatabase();
  final sessionStore = createPlatformSessionStore();
  final authClient = serverConfig.useLocalDemoAccount
      ? LocalDemoAuthClient()
      : createSupabaseAuthClient(
          Supabase.instance.client,
          googleWebClientId: serverConfig.googleWebClientId,
        );
  final accountRepo = AccountRepository(
    db: localDatabase,
    authClient: authClient,
    sessionStore: sessionStore,
    clock: const SystemClock(),
    idGenerator: const UuidIdGenerator(),
  );
  final restoredSession = await accountRepo.restoreSession();

  runApp(
    ProviderScope(
      overrides: [
        serverConfigProvider.overrideWithValue(serverConfig),
        databaseProvider.overrideWithValue(localDatabase),
        localSessionStoreProvider.overrideWithValue(sessionStore),
        authClientProvider.overrideWithValue(authClient),
        localNotificationAdapterProvider.overrideWithValue(
          FlutterLocalNotificationAdapter(),
        ),
        sessionControllerProvider.overrideWith(
          () => SessionController(initialSession: restoredSession),
        ),
      ],
      child: const BukuTimbangApp(),
    ),
  );
}
