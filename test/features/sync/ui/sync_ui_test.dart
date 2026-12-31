import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/sync/ui/action_required_screen.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'UC-02-T4: SyncStatusBadge increments when writing, drops to 0 on sync, and shows outage message',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: SyncStatusBadge()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially 0 pending.
      expect(find.text('Semua catatan sudah terkirim'), findsOneWidget);

      // User writes 5 receipts offline -> badge rises to 5.
      container.read(syncIndicatorProvider.notifier).setPendingCount(5);
      await tester.pumpAndSettle();
      expect(find.text('5 catatan belum terkirim'), findsOneWidget);

      // Server outage -> displays reassuring message.
      container.read(syncIndicatorProvider.notifier).setServerDegraded(true);
      await tester.pumpAndSettle();
      expect(
        find.text('Server sedang bermasalah, catatan aman di HP ini'),
        findsOneWidget,
      );

      // Sync completes -> count drops back to 0 and outage banner disappears.
      container.read(syncIndicatorProvider.notifier).setServerDegraded(false);
      container.read(syncIndicatorProvider.notifier).setPendingCount(0);
      await tester.pumpAndSettle();
      expect(find.text('Semua catatan sudah terkirim'), findsOneWidget);
      expect(find.byKey(const Key('sync_server_degraded_text')), findsNothing);

      // Phone clock is wrong and records have waited for more than a day.
      final indicator = container.read(syncIndicatorProvider.notifier);
      indicator
        ..setClockSkewed(true)
        ..setPendingOverOneDay(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sync_clock_skewed_text')), findsOneWidget);
      expect(
        find.byKey(const Key('sync_pending_over_one_day_text')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'UC-02-T2: ActionRequiredScreen displays rejected uploads with readable reasons',
    (tester) async {
      const rejectedItems = [
        RejectedUpload(
          id: 'rej-1',
          table: 'nota_lahan',
          rowId: 'nl-9',
          payloadJson: '{}',
          reason:
              'Lahan atau garapan sudah ditutup dan tidak menerima catatan baru.',
          rejectedAt: '2026-12-28T08:00:00Z',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            openRejectedUploadsProvider.overrideWith(
              (ref) async => rejectedItems,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ActionRequiredScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Perlu tindakan'), findsOneWidget);
      expect(
        find.text(
          'Lahan atau garapan sudah ditutup dan tidak menerima catatan baru.',
        ),
        findsOneWidget,
      );
    },
  );
}
