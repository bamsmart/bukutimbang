import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/notifications/device_notification_service.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/core/sync/supabase_sync_transport.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final _messengerKey = GlobalKey<ScaffoldMessengerState>();

/// Tells the user that a tapped action failed. Screens that save with
/// `try/finally` would otherwise stop silently and look as if they had saved.
void showActionFailedMessage() {
  final messenger = _messengerKey.currentState;
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          lookupAppLocalizations(const Locale('id')).actionFailedMessage,
        ),
      ),
    );
}

class BukuTimbangApp extends ConsumerWidget {
  const BukuTimbangApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(authStateSyncProvider);
    ref.watch(syncLifecycleProvider);
    ref.watch(photoSyncLifecycleProvider);
    ref.watch(fcmTokenLifecycleProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      scaffoldMessengerKey: _messengerKey,
      onGenerateTitle: (context) => AppLocalizations.of(context)!.appName,
      theme: AppTheme.light(),
      routerConfig: router,
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
    );
  }
}
