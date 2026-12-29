import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/data/account_repository.dart';
import 'package:bukutimbang/features/account/data/auth_client.dart';
import 'package:bukutimbang/features/account/data/local_session_store.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'id_ID';
  await initializeDateFormatting('id_ID');

  final serverConfig = ServerConfig.fromEnvironment();
  if (serverConfig.hasServerEndpoints) {
    await Supabase.initialize(
      url: serverConfig.supabaseUrl,
      publishableKey: serverConfig.supabaseAnonKey,
    );
  }

  final localDatabase = await openLocalDatabase();
  final sessionStore = FileSessionStore();
  final authClient = serverConfig.useLocalDemoAccount
      ? LocalDemoAuthClient()
      : SupabaseAuthClient(Supabase.instance.client);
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
        sessionControllerProvider.overrideWith(
          () => SessionController(initialSession: restoredSession),
        ),
      ],
      child: const BukuTimbangApp(),
    ),
  );
}
