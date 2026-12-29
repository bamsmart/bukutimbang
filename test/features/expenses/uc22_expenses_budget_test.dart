import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/notifications/local_reminder_scheduler.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/data/calendar_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/ui/budget_actual_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expenses_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FixedClock implements Clock {
  final DateTime _now;
  _FixedClock(this._now);

  @override
  DateTime nowUtc() => _now.toUtc();

  @override
  String nowIsoUtc() => _now.toUtc().toIso8601String();
}

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'exp-id-${(++_n).toString().padLeft(4, '0')}';
}

void main() {
  group('UC-22-T1: R8 expense split, 4 responsibility modes & area split', () {
    test('K1 + all 4 responsibility modes and both payers', () {
      // 1. Owner 100%, paid by owner -> worker portion 0 -> skip buku_kas
      final ownerAllOwnerPaid = calculateExpenseSplitR8(
        amountRupiah: 1000000,
        mode: ExpenseResponsibilityMode.ownerAll,
        paidBy: ExpensePayer.owner,
      );
      expect(ownerAllOwnerPaid.ownerPortionRupiah, 1000000);
      expect(ownerAllOwnerPaid.workerPortionRupiah, 0);
      expect(ownerAllOwnerPaid.ledgerEntryType, isNull);
      expect(ownerAllOwnerPaid.ledgerEntryAmountRupiah, 0);

      // 2. Worker 100%, paid by worker -> owner portion 0 -> skip buku_kas
      final workerAllWorkerPaid = calculateExpenseSplitR8(
        amountRupiah: 500000,
        mode: ExpenseResponsibilityMode.workerAll,
        paidBy: ExpensePayer.worker,
      );
      expect(workerAllWorkerPaid.ownerPortionRupiah, 0);
      expect(workerAllWorkerPaid.workerPortionRupiah, 500000);
      expect(workerAllWorkerPaid.ledgerEntryType, isNull);

      // 3. K1: 50/50 agreed split, Rp1.000.000 paid by worker -> penggantian Rp500.000
      final splitWorkerPaid = calculateExpenseSplitR8(
        amountRupiah: 1000000,
        mode: ExpenseResponsibilityMode.agreedSplit,
        agreedOwnerBp: 5000,
        paidBy: ExpensePayer.worker,
      );
      expect(splitWorkerPaid.ownerPortionRupiah, 500000);
      expect(splitWorkerPaid.workerPortionRupiah, 500000);
      expect(splitWorkerPaid.ledgerEntryType, LedgerEntryType.reimbursement);
      expect(splitWorkerPaid.ledgerEntryAmountRupiah, 500000);

      // 4. Before-split (1/3 exact = 3333 bp), paid by owner -> biaya_ditanggung_penggarap = 2/3
      final beforeSplitOwnerPaid = calculateExpenseSplitR8(
        amountRupiah: 1000000,
        mode: ExpenseResponsibilityMode.beforeSplit,
        plotShareOwnerBp: 3333,
        paidBy: ExpensePayer.owner,
      );
      expect(beforeSplitOwnerPaid.ownerPortionRupiah, 333333);
      expect(beforeSplitOwnerPaid.workerPortionRupiah, 666667);
      expect(
        beforeSplitOwnerPaid.ledgerEntryType,
        LedgerEntryType.workerBorneCost,
      );
      expect(beforeSplitOwnerPaid.ledgerEntryAmountRupiah, 666667);
    });

    test('Split one receipt across plots by area preserves exact sum', () {
      final split = splitExpenseByPlotArea(
        totalAmountRupiah: 1000000,
        plots: const [
          PlotAreaShareInput(plotId: 'p1', areaM2: 10000),
          PlotAreaShareInput(plotId: 'p2', areaM2: 10000),
          PlotAreaShareInput(plotId: 'p3', areaM2: 10000),
        ],
      );
      expect(split['p1'], 333333);
      expect(split['p2'], 333333);
      expect(split['p3'], 333334);
      expect(split.values.fold<int>(0, (s, v) => s + v), 1000000);

      expect(
        validateManualPlotExpenseSplit(
          totalAmountRupiah: 1000000,
          amountByPlotId: const {'p1': 600000, 'p2': 400000},
        ),
        isTrue,
      );
      expect(
        validateManualPlotExpenseSplit(
          totalAmountRupiah: 1000000,
          amountByPlotId: const {'p1': 600000, 'p2': 300000},
        ),
        isFalse,
      );
    });

    test('T4: Cost per hectare matches spec example (Rp5.050.000 / 2 ha = Rp2.525.000/ha)', () {
      expect(
        calculateCostPerHectareRupiah(
          actualCostRupiah: 5050000,
          areaM2: 20000,
        ),
        2525000,
      );
      expect(
        calculateCostPerKgRupiah(
          actualCostRupiah: 5050000,
          totalNettoGram: 4000000, // 4000 kg
        ),
        1263, // 1262.5 rounded half-up -> 1263
      );
    });

    test('Unit price >20% anomaly check without floating-point money math', () {
      // Previous: 10 sacks for Rp3.000.000 (Rp300.000/sack)
      // New: 10 sacks for Rp3.600.000 (exactly +20%) -> NOT flagged
      expect(
        isUnitPriceExcessivelyHigher(
          newAmountRupiah: 3600000,
          newQuantity: 10,
          prevAmountRupiah: 3000000,
          prevQuantity: 10,
        ),
        isFalse,
      );
      // New: 10 sacks for Rp3.610.000 (> +20%) -> flagged!
      expect(
        isUnitPriceExcessivelyHigher(
          newAmountRupiah: 3610000,
          newQuantity: 10,
          prevAmountRupiah: 3000000,
          prevQuantity: 10,
        ),
        isTrue,
      );
    });
  });

  group('UC-22 SQLite repository integration (K1-K5, T2, T4, T5)', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late _FixedClock clock;
    late _SeqId ids;
    late PlotRepository plotRepo;
    late CalendarRepository calRepo;
    late ExpenseRepository expRepo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('uc22_exp_test_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc22.sqlite'));
      clock = _FixedClock(DateTime.utc(2026, 7, 15, 9, 0));
      ids = _SeqId();
      plotRepo = PlotRepository(db: db, idGenerator: ids, clock: clock);
      calRepo = CalendarRepository(
        db: db,
        idGenerator: ids,
        clock: clock,
        reminderScheduler: LocalReminderScheduler(
          adapter: InMemoryLocalNotificationAdapter(),
        ),
      );
      expRepo = ExpenseRepository(db: db, idGenerator: ids, clock: clock);
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('K1 + K3 + T2 + T5: worker expense waits approval, owner approves -> penggantian Rp500.000, payReimbursement zeroes efek_ganti; worker blocked from self-approval', () async {
      final reg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet A',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 5000,
      );

      // Worker records Rp1.000.000 split 50/50 paid by worker
      final rec = await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
        category: 'Pupuk',
        amountRupiah: 1000000,
        ownerPortionBp: 5000,
        paidBy: ExpensePayer.worker,
        payDateYmd: '2026-07-10',
        useDateYmd: '2026-07-10',
      );
      // K3: Not yet approved -> no buku_kas entry yet, not in budget realization
      expect(rec.expense.isApproved, isFalse);
      expect(
        await expRepo.getReimbursementBalance(
          plotId: reg.plot.id,
          tenancyId: reg.tenancy.id,
        ),
        0,
      );
      final preSummary = await expRepo.loadBudgetVsActual(
        plotId: reg.plot.id,
        year: 2026,
      );
      expect(preSummary.totalActualRupiah, 0);

      // T3: Worker CANNOT approve their own expense
      expect(
        () => expRepo.approveExpense(
          expenseId: rec.expense.id,
          actorAccountId: 'worker-1',
          deviceCode: 'dev-w',
        ),
        throwsA(isA<OwnerOnlyExpenseException>()),
      );

      // K1: Owner approves -> writes penggantian Rp500.000
      final approved = await expRepo.approveExpense(
        expenseId: rec.expense.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      expect(approved.isApproved, isTrue);
      expect(
        await expRepo.getReimbursementBalance(
          plotId: reg.plot.id,
          tenancyId: reg.tenancy.id,
        ),
        500000,
      );

      // T5: Owner pays partial Rp300.000 -> remaining efek_ganti = Rp200.000
      await expRepo.recordReimbursementPayment(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        amountRupiah: 300000,
      );
      expect(
        await expRepo.getReimbursementBalance(
          plotId: reg.plot.id,
          tenancyId: reg.tenancy.id,
        ),
        200000,
      );

      // Owner-paid expense split 50/50 -> auto-approved & writes biaya_ditanggung_penggarap
      final ownerPaid = await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Obat',
        amountRupiah: 400000,
        ownerPortionBp: 5000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-07-12',
      );
      expect(ownerPaid.expense.isApproved, isTrue);
      final shareBalRow = await db.get(
        '''
        SELECT COALESCE(SUM(efek_bagian), 0) AS bal
        FROM buku_kas WHERE lahan_id = ?
        ''',
        [reg.plot.id],
      );
      expect(shareBalRow['bal'], 200000);

      // Cancel approved owner-paid expense -> appends pembalik, zeroes efek_bagian
      await expRepo.cancelApprovedExpense(
        expenseId: ownerPaid.expense.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        reason: 'Salah nominal',
      );
      final afterCancelRow = await db.get(
        '''
        SELECT COALESCE(SUM(efek_bagian), 0) AS bal
        FROM buku_kas WHERE lahan_id = ?
        ''',
        [reg.plot.id],
      );
      expect(afterCancelRow['bal'], 0);
    });

    test('K2 + K4 + T4: budget Rp5.200.000 vs actual Rp5.050.000 -> -Rp150.000 & Rp2.525.000/ha; 10 sacks bought - 7 spread -> 3 remaining alert after 30 days', () async {
      final reg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet 2ha',
        commodity: PlotCommodity.rubber,
        areaM2: 20000, // 2 ha
        workerSetupMode: WorkerSetupMode.self,
      );

      await expRepo.saveAnnualBudget(
        plotId: reg.plot.id,
        year: 2026,
        category: 'Pupuk',
        budgetRupiah: 3400000,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      await expRepo.saveAnnualBudget(
        plotId: reg.plot.id,
        year: 2026,
        category: 'Lainnya',
        budgetRupiah: 1800000,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );

      // Owner-paid operational expenses summing to Rp5.050.000 (100% owner)
      // Including 10 sacks of fertilizer bought
      await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Pupuk',
        amountRupiah: 3300000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-06-01',
        useDateYmd: '2026-06-10',
        quantityBought: 10,
        unit: 'karung',
      );
      await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Lainnya',
        amountRupiah: 1750000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-06-05',
        useDateYmd: '2026-06-05',
      );

      // K4: 7 sacks spread on 2026-06-10
      final act = await calRepo.createActivity(
        plotId: reg.plot.id,
        taskName: 'Pemupukan',
        plannedDateYmd: '2026-06-10',
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
      );
      await calRepo.completeActivity(
        activityId: act.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        completedDateYmd: '2026-06-10',
        photoPath: 'kamera/pupuk.jpg',
        usedQuantity: 7,
        unit: 'karung',
      );

      // Check 35 days later (2026-07-15) -> K2, T4, K4
      final summary = await expRepo.loadBudgetVsActual(
        plotId: reg.plot.id,
        year: 2026,
        todayYmd: '2026-07-15',
      );
      expect(summary.totalBudgetRupiah, 5200000);
      expect(summary.totalActualRupiah, 5050000);
      expect(summary.varianceRupiah, -150000); // K2
      expect(summary.costPerHectareRupiah, 2525000); // T4
      expect(summary.completedTasksCount, 1);

      // K4: 3 sacks remaining flagged after 30 days
      final fertilizerStock = summary.stockItems.single;
      expect(fertilizerStock.boughtQuantity, 10);
      expect(fertilizerStock.usedQuantity, 7);
      expect(fertilizerStock.remainingQuantity, 3);
      expect(fertilizerStock.needsExplanationAfter30Days, isTrue);
    });

    test('K5: reusing same photo sha256 across two expenses flags BOTH expenses', () async {
      final reg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet A',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.self,
      );

      final first = await expRepo.recordExpense(
        plotId: reg.plot.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Pupuk',
        amountRupiah: 500000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-07-01',
        photoPath: 'kamera/nota1.jpg',
        photoSha256: 'sha256-same-receipt',
      );
      expect(first.duplicateExpenseIds, isEmpty);

      final second = await expRepo.recordExpense(
        plotId: reg.plot.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Pupuk',
        amountRupiah: 500000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-07-02',
        photoPath: 'kamera/nota2.jpg',
        photoSha256: 'sha256-same-receipt',
      );
      expect(second.duplicateExpenseIds, [first.expense.id]);

      // Reload both expenses -> BOTH have duplicate flag set!
      final list = await expRepo.listExpensesForPlot(reg.plot.id);
      expect(list.length, 2);
      expect(list.every((e) => e.hasDuplicatePhotoFlag), isTrue);
    });
  });

  group('UC-22-T3 & T4 Widget tests', () {
    Widget wrap(Widget child) {
      return ProviderScope(
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      );
    }

    testWidgets('Worker cannot see Approve/Reject buttons on own pending expense; owner sees them', (tester) async {
      const pending = PlotExpense(
        id: 'e1',
        plotId: 'p1',
        category: 'Pupuk',
        amountRupiah: 1000000,
        ownerPortionBp: 5000,
        paidBy: ExpensePayer.worker,
        payDateYmd: '2026-07-10',
        group: ExpenseGroup.operational,
        hasDuplicatePhotoFlag: true,
        createdAt: '2026-07-10T00:00:00Z',
        createdBy: 'worker-1',
      );

      // Worker view: no approve/reject buttons
      await tester.pumpWidget(
        wrap(
          const ExpensesScreen(
            args: ExpensesScreenArgs(
              plotId: 'p1',
              plotName: 'Kebun Karet',
              plotShareOwnerBp: 5000,
              isOwner: false,
              actorAccountId: 'worker-1',
              deviceCode: 'dev-w',
            ),
            preloadedExpenses: [pending],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('approve_expense_e1')), findsNothing);
      expect(find.byKey(const Key('reject_expense_e1')), findsNothing);
      expect(find.byKey(const Key('worker_cannot_approve_note')), findsOneWidget);
      expect(find.byKey(const Key('expense_dup_badge_e1')), findsOneWidget);

      // Owner view: Approve & Reject visible
      String? approvedId;
      await tester.pumpWidget(
        wrap(
          ExpensesScreen(
            args: const ExpensesScreenArgs(
              plotId: 'p1',
              plotName: 'Kebun Karet',
              plotShareOwnerBp: 5000,
              isOwner: true,
              actorAccountId: 'owner-1',
              deviceCode: 'dev-o',
            ),
            preloadedExpenses: const [pending],
            onApproveOverride: (id) async => approvedId = id,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('approve_expense_e1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('approve_expense_e1')));
      await tester.pumpAndSettle();
      expect(approvedId, 'e1');
    });

    testWidgets('BudgetActualScreen renders variance, cost/ha, completed tasks & 30-day stock alert', (tester) async {
      const summary = BudgetActualSummary(
        plotId: 'p1',
        year: 2026,
        areaM2: 20000,
        totalBudgetRupiah: 5200000,
        totalActualRupiah: 5050000,
        varianceRupiah: -150000,
        costPerHectareRupiah: 2525000,
        costPerKgRupiah: 1263,
        completedTasksCount: 4,
        categories: [
          BudgetCategoryComparison(
            category: 'Pupuk',
            budgetRupiah: 3400000,
            actualRupiah: 3300000,
            varianceRupiah: -100000,
          ),
        ],
        stockItems: [
          StockItemStatus(
            category: 'Pupuk',
            unit: 'karung',
            boughtQuantity: 10,
            usedQuantity: 7,
            remainingQuantity: 3,
            lastUsageDateYmd: '2026-06-10',
            daysSinceLastUsage: 35,
            needsExplanationAfter30Days: true,
          ),
        ],
      );

      await tester.pumpWidget(
        wrap(
          const BudgetActualScreen(
            args: BudgetActualArgs(
              plotId: 'p1',
              plotName: 'Kebun Karet',
              year: 2026,
              actorAccountId: 'owner-1',
              deviceCode: 'dev-o',
            ),
            preloadedSummary: summary,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('2.525.000'), findsOneWidget);
      expect(find.textContaining('150.000'), findsOneWidget);
      expect(find.byKey(const Key('completed_tasks_count')), findsOneWidget);
      expect(find.byKey(const Key('stock_alert_Pupuk')), findsOneWidget);
    });
  });

  group('UC-22-T6: RLS & server approval trigger verification', () {
    test('RLS migration restricts anggaran_kebun to owner and guards disetujui_pada via trigger', () {
      final sql = File(
        'supabase/migrations/20261229000014_uc22_expenses_rls.sql',
      ).readAsStringSync();
      expect(sql, contains('anggaran_kebun_owner_only'));
      expect(sql, contains('biaya_kebun_insert_owner_or_unapproved_worker'));
      expect(sql, contains('enforce_biaya_kebun_owner_approval'));
      expect(sql, contains('biaya_kebun.disetujui_pada IS NULL'));
    });
  });
}
