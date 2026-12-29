import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/activity/data/member_activity_repository.dart';
import 'package:bukutimbang/features/activity/domain/member_activity_calculator.dart';
import 'package:bukutimbang/features/activity/ui/member_activity_screen.dart';
import 'package:bukutimbang/features/debts/data/debt_due_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_fifo_allocator.dart';
import 'package:bukutimbang/features/debts/ui/due_debts_screen.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeActivityRepo implements MemberActivityRepository {
  final List<MemberActivitySummary> items;
  _FakeActivityRepo(this.items);

  @override
  Future<List<MemberActivitySummary>> loadActivity({
    required String businessId,
    String? fromYmd,
    String? toYmd,
    bool activeMembersOnly = true,
  }) async => items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDueDebtRepo implements DebtDueRepository {
  final List<DueDebtReminderItem> items;
  _FakeDueDebtRepo(this.items);

  @override
  Future<List<DueDebtReminderItem>> listDueDebts({
    required String businessId,
    int windowDays = 7,
  }) async => items;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SpyWhatsappLauncher implements WhatsappLauncher {
  final List<({String? number, String message})> sent = [];

  @override
  Future<bool> openInvite({
    String? whatsappNumber,
    required String message,
  }) async {
    sent.add((number: whatsappNumber, message: message));
    return true;
  }
}

Widget _wrap(Widget child, {required List<dynamic> overrides}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets('UC-28 K1 UI: displays "12 dari 15 kali timbang"', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const MemberActivityScreen(businessId: 'biz-1'),
        overrides: [
          memberActivityRepositoryProvider.overrideWithValue(
            _FakeActivityRepo(const [
              MemberActivitySummary(
                memberId: 'm1',
                memberName: 'Pak Slamet',
                attendedSessions: 12,
                eligibleClosedSessions: 15,
                attendanceBp: 8000,
              ),
            ]),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pak Slamet'), findsOneWidget);
    expect(find.text('12 dari 15 kali timbang'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
  });

  testWidgets(
    'UC-28-T3 UI: disputed debt has no Ingatkan button and WA never fires until tapped',
    (tester) async {
      final spyWa = _SpyWhatsappLauncher();

      await tester.pumpWidget(
        _wrap(
          const DueDebtsScreen(businessId: 'biz-1'),
          overrides: [
            whatsappLauncherProvider.overrideWithValue(spyWa),
            debtDueRepositoryProvider.overrideWithValue(
              _FakeDueDebtRepo(const [
                DueDebtReminderItem(
                  memberId: 'm1',
                  memberName: 'Pak Joko',
                  whatsappNumber: '08123456789',
                  debtState: DebtState.normal,
                  ledgerId: 'd1',
                  originalAmount: 500000,
                  remainingAmount: 300000,
                  dueDateYmd: '2026-12-31',
                  daysUntilDue: 2,
                ),
                DueDebtReminderItem(
                  memberId: 'm2',
                  memberName: 'Pak Tono',
                  whatsappNumber: '08198765432',
                  debtState: DebtState.disputed,
                  ledgerId: 'd2',
                  originalAmount: 200000,
                  remainingAmount: 200000,
                  dueDateYmd: '2026-12-27',
                  daysUntilDue: -2,
                ),
              ]),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Never sent automatically on screen load.
      expect(spyWa.sent, isEmpty);

      // Disputed debt has NO Ingatkan button.
      expect(find.byKey(const Key('due_debt_remind_d2')), findsNothing);
      expect(find.byKey(const Key('due_debt_disputed_d2')), findsOneWidget);

      // Normal debt has Ingatkan button; tapping it opens WA with prefilled message.
      expect(find.byKey(const Key('due_debt_remind_d1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('due_debt_remind_d1')));
      await tester.pumpAndSettle();

      expect(spyWa.sent.length, 1);
      expect(spyWa.sent.first.number, '08123456789');
      expect(spyWa.sent.first.message, contains('Pak Joko'));
      expect(spyWa.sent.first.message, contains('Rp300.000'));
    },
  );
}
