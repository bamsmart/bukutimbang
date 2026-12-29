import 'dart:convert';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/owner_reports/data/owner_report_repository.dart';
import 'package:bukutimbang/features/owner_reports/domain/net_income.dart';
import 'package:bukutimbang/features/owner_reports/ui/owner_net_report_screen.dart';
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
  String nextId() => 'rep-id-${(++_n).toString().padLeft(4, '0')}';
}

void main() {
  group('UC-23-T1: R9_penghasilan_bersih vectors & R10 cash in hand', () {
    test('ALL vectors in docs/contoh-hitungan.json#R9_penghasilan_bersih pass (K1, K2, loss)', () {
      final raw = File('docs/contoh-hitungan.json').readAsStringSync();
      final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
      final vectors = (jsonMap['R9_penghasilan_bersih'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(vectors, isNotEmpty);

      for (final v in vectors) {
        final nama = v['nama'] as String;
        final masukan = v['masukan'] as Map<String, dynamic>;
        final hasil = v['hasil'] as Map<String, dynamic>;

        final share = calculateShareSplit(
          valueRupiah: masukan['nilai_penjualan'] as int,
          ownerShareBp: masukan['bagian_pemilik_bp'] as int,
        );
        expect(
          share.ownerShareRupiah,
          hasil['bagian_pemilik'],
          reason: '$nama: bagian_pemilik',
        );

        final expenses = (masukan['biaya'] as List<dynamic>)
            .cast<Map<String, dynamic>>()
            .map(
              (b) => NetIncomeExpenseInput(
                amountRupiah: b['jumlah'] as int,
                ownerPortionBp: b['porsi_pemilik_bp'] as int,
              ),
            )
            .toList();

        final result = calculateOwnerNetIncomeR9(
          ownerIncomeRupiah: share.ownerShareRupiah,
          expenses: expenses,
        );
        expect(
          result.ownerOperationalExpenseRupiah,
          hasil['biaya_pemilik'],
          reason: '$nama: biaya_pemilik',
        );
        expect(
          result.netIncomeRupiah,
          hasil['bersih'],
          reason: '$nama: bersih',
        );
      }
    });

    test('Investments stay strictly outside R9 net income; unapproved expenses excluded', () {
      final res = calculateOwnerNetIncomeR9(
        ownerIncomeRupiah: 10000000,
        expenses: const [
          NetIncomeExpenseInput(
            amountRupiah: 2000000,
            ownerPortionBp: 10000,
            group: ExpenseGroup.operational,
            isApproved: true,
          ),
          NetIncomeExpenseInput(
            amountRupiah: 5000000,
            ownerPortionBp: 10000,
            group: ExpenseGroup.investment,
            isApproved: true,
          ),
          NetIncomeExpenseInput(
            amountRupiah: 1000000,
            ownerPortionBp: 10000,
            group: ExpenseGroup.operational,
            isApproved: false,
          ),
        ],
      );
      expect(res.ownerOperationalExpenseRupiah, 2000000);
      expect(res.netIncomeRupiah, 8000000);
      expect(res.ownerInvestmentExpenseRupiah, 5000000);
    });

    test('K3: R10 cash-in-hand excludes unconfirmed remittances', () {
      // Net income has Rp665.000 share, none received yet -> cash in hand = 0
      expect(
        calculateCashInHandR10(
          confirmedRemittancesForShareRupiah: 0,
          ownerPaidOperationalExpensesRupiah: 0,
          reimbursementPaidByOwnerRupiah: 0,
        ),
        0,
      );
      // Once Rp665.000 confirmed minus Rp150.000 reimbursement paid -> Rp515.000
      expect(
        calculateCashInHandR10(
          confirmedRemittancesForShareRupiah: 665000,
          ownerPaidOperationalExpensesRupiah: 0,
          reimbursementPaidByOwnerRupiah: 150000,
        ),
        515000,
      );
    });
  });

  group('UC-23 SQLite repository integration (K1-K4, T2, T4, T5)', () {
    late Directory tempDir;
    late PowerSyncDatabase db;
    late _FixedClock clock;
    late _SeqId ids;
    late PlotRepository plotRepo;
    late ExpenseRepository expRepo;
    late OwnerReportRepository repRepo;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('uc23_rep_test_');
      db = await openLocalDatabase(path: p.join(tempDir.path, 'uc23.sqlite'));
      clock = _FixedClock(DateTime.utc(2026, 8, 1, 9, 0));
      ids = _SeqId();
      plotRepo = PlotRepository(db: db, idGenerator: ids, clock: clock);
      expRepo = ExpenseRepository(db: db, idGenerator: ids, clock: clock);
      repRepo = OwnerReportRepository(db: db);
    });

    tearDown(() async {
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Future<void> insertPlotReceipt({
      required String id,
      required String plotId,
      required String tenancyId,
      required String dateYmd,
      required int nettoGram,
      int? valueRupiah,
      int? ownerShareRupiah,
      String sourceLabel = 'nota_pengepul',
      String collectorName = 'Toke Ali',
    }) async {
      await db.execute(
        '''
        INSERT INTO nota_lahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, nota_id, nota_luar_id, tanggal,
          nama_pengepul, bruto_gram, potongan_gram, netto_gram,
          kg_perkiraan, harga_per_kg, penyesuaian, keterangan_penyesuaian,
          nilai, bagian_pemilik, bagian_penggarap, label_sumber,
          pihak_sama, dihubungkan_susulan, ganda_dari_id,
          uang_diterima_pada, alasan_mutu, foto_path,
          ditolak_penggarap_pada, dibatalkan_pada
        ) VALUES (
          ?, '2026-08-01T00:00:00Z', 'owner-1', 'dev-1',
          ?, ?, NULL, NULL, ?,
          ?, ?, 0, ?,
          0, 14000, 0, NULL,
          ?, ?, ?, ?,
          0, 0, NULL,
          NULL, NULL, NULL,
          NULL, NULL
        )
        ''',
        [
          id,
          plotId,
          tenancyId,
          dateYmd,
          collectorName,
          nettoGram,
          nettoGram,
          valueRupiah,
          ownerShareRupiah,
          valueRupiah != null && ownerShareRupiah != null
              ? valueRupiah - ownerShareRupiah
              : null,
          sourceLabel,
        ],
      );
    }

    test('K1 + K3 + T2 + T5: annual equals sum of 12 months, unconfirmed share excluded from cash-in-hand, spread mode explains stock diff', () async {
      final reg = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun Karet Utama',
        commodity: PlotCommodity.rubber,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Budi',
        ownerShareBp: 5000,
      );

      // K1: Total sales Rp55.440.000 (50% = Rp27.720.000) across 2 months
      await insertPlotReceipt(
        id: 'nl-1',
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        dateYmd: '2026-03-10',
        nettoGram: 2000000,
        valueRupiah: 28000000,
        ownerShareRupiah: 14000000,
      );
      await insertPlotReceipt(
        id: 'nl-2',
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        dateYmd: '2026-06-15',
        nettoGram: 1960000,
        valueRupiah: 27440000,
        ownerShareRupiah: 13720000,
        sourceLabel: 'dicatat_sendiri', // unverified -> counted + noted below total
      );
      // Price-pending receipt -> NOT counted, surfaced in count + gram
      await insertPlotReceipt(
        id: 'nl-pending',
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        dateYmd: '2026-07-01',
        nettoGram: 50000,
        valueRupiah: null,
        ownerShareRupiah: null,
      );

      // Owner expenses Rp5.050.000 total: Rp3.300.000 used, Rp1.750.000 still stock (useDate = null)
      await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Pupuk',
        amountRupiah: 3300000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-02-01',
        useDateYmd: '2026-02-15',
      );
      await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Stok Pupuk',
        amountRupiah: 1750000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-07-01',
        useDateYmd: null, // still stock!
      );
      // Investment expense (outside net!)
      await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        category: 'Bibit Peremajaan',
        amountRupiah: 4000000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-04-01',
        group: ExpenseGroup.investment,
      );
      // Unapproved worker expense (UC-22 K3 -> MUST NOT count!)
      await expRepo.recordExpense(
        plotId: reg.plot.id,
        tenancyId: reg.tenancy.id,
        actorAccountId: 'worker-1',
        deviceCode: 'dev-w',
        category: 'Obat',
        amountRupiah: 900000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.worker,
        payDateYmd: '2026-05-01',
      );

      // Cash-date mode report (K1)
      final cashRep = await repRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
        plotId: reg.plot.id,
        distributionMode: ExpenseDistributionMode.cashDate,
      );
      expect(cashRep.totalIncomeRupiah, 27720000);
      expect(cashRep.totalOperationalExpenseRupiah, 5050000);
      expect(cashRep.totalNetIncomeRupiah, 22670000); // K1 exact!
      expect(cashRep.totalInvestmentRupiah, 4000000);
      expect(cashRep.pricePendingCount, 1);
      expect(cashRep.pricePendingGram, 50000);
      expect(cashRep.unverifiedIncomeRupiah, 13720000);

      // K3: No confirmed remittances yet -> cash in hand = 0 - 5.050.000 = -5.050.000
      expect(cashRep.totalCashInHandRupiah, -5050000);

      // T2 invariant: sum of 12 months == annual total
      expect(
        cashRep.months.fold<int>(0, (s, m) => s + m.incomeRupiah),
        cashRep.totalIncomeRupiah,
      );
      expect(
        cashRep.months.fold<int>(0, (s, m) => s + m.operationalExpenseRupiah),
        cashRep.totalOperationalExpenseRupiah,
      );
      expect(
        cashRep.months.fold<int>(0, (s, m) => s + m.netIncomeRupiah),
        cashRep.totalNetIncomeRupiah,
      );

      // Month 2 had Rp0 income & Rp3.300.000 expense -> negative month!
      expect(cashRep.months[1].netIncomeRupiah, -3300000);
      // T4 drill-down traceable to receipt & expense IDs
      expect(cashRep.months[2].receipts.single.plotReceiptId, 'nl-1');
      expect(cashRep.months[1].expenses.single.category, 'Pupuk');

      // T5 spread mode: stock (Rp1.750.000 with null tanggal_pakai) causes difference
      final spreadRep = await repRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
        plotId: reg.plot.id,
        distributionMode: ExpenseDistributionMode.spreadTwelveMonths,
      );
      expect(spreadRep.totalOperationalExpenseRupiah, 3300000);
      expect(spreadRep.cashVsSpreadDifferenceRupiah, 1750000);
      expect(
        spreadRep.months.fold<int>(0, (s, m) => s + m.operationalExpenseRupiah),
        3300000,
      );
    });

    test('K4: sum of 3 individual plot reports == all-plots report; rubber & palm kg kept separate; sorted by net/ha; closed plot included', () async {
      final p1 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pemilik',
        deviceCode: 'd1',
        plotName: 'Karet 1 ha',
        commodity: PlotCommodity.rubber,
        areaM2: 10000,
        workerSetupMode: WorkerSetupMode.self,
      );
      final p2 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pemilik',
        deviceCode: 'd1',
        plotName: 'Sawit 2 ha',
        commodity: PlotCommodity.oilPalm,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.self,
      );
      final p3 = await plotRepo.registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pemilik',
        deviceCode: 'd1',
        plotName: 'Karet Berhenti 1 ha',
        commodity: PlotCommodity.rubber,
        areaM2: 10000,
        workerSetupMode: WorkerSetupMode.self,
      );
      // Close plot 3 -> must still appear in 2026 because it had sales in 2026
      await db.execute("UPDATE lahan SET status = 'berhenti' WHERE id = ?", [
        p3.plot.id,
      ]);

      await insertPlotReceipt(
        id: 'r1',
        plotId: p1.plot.id,
        tenancyId: p1.tenancy.id,
        dateYmd: '2026-04-01',
        nettoGram: 300000,
        valueRupiah: 4200000,
        ownerShareRupiah: 4200000,
      );
      await insertPlotReceipt(
        id: 'r2',
        plotId: p2.plot.id,
        tenancyId: p2.tenancy.id,
        dateYmd: '2026-04-02',
        nettoGram: 2000000,
        valueRupiah: 5200000,
        ownerShareRupiah: 5200000,
      );
      await insertPlotReceipt(
        id: 'r3',
        plotId: p3.plot.id,
        tenancyId: p3.tenancy.id,
        dateYmd: '2026-02-10',
        nettoGram: 150000,
        valueRupiah: 2100000,
        ownerShareRupiah: 2100000,
      );

      await expRepo.recordExpense(
        plotId: p1.plot.id,
        actorAccountId: 'owner-1',
        deviceCode: 'd1',
        category: 'Pupuk',
        amountRupiah: 500000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-04-05',
      );
      await expRepo.recordExpense(
        plotId: p2.plot.id,
        actorAccountId: 'owner-1',
        deviceCode: 'd1',
        category: 'Pupuk',
        amountRupiah: 1200000,
        ownerPortionBp: 10000,
        paidBy: ExpensePayer.owner,
        payDateYmd: '2026-04-06',
      );

      final rep1 = await repRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
        plotId: p1.plot.id,
      );
      final rep2 = await repRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
        plotId: p2.plot.id,
      );
      final rep3 = await repRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
        plotId: p3.plot.id,
      );
      final allRep = await repRepo.loadAnnualReport(
        ownerAccountId: 'owner-1',
        year: 2026,
      );

      // K4 exact equality across all 3 plots
      expect(
        allRep.totalIncomeRupiah,
        rep1.totalIncomeRupiah + rep2.totalIncomeRupiah + rep3.totalIncomeRupiah,
      );
      expect(
        allRep.totalOperationalExpenseRupiah,
        rep1.totalOperationalExpenseRupiah +
            rep2.totalOperationalExpenseRupiah +
            rep3.totalOperationalExpenseRupiah,
      );
      expect(
        allRep.totalNetIncomeRupiah,
        rep1.totalNetIncomeRupiah +
            rep2.totalNetIncomeRupiah +
            rep3.totalNetIncomeRupiah,
      );

      // Rubber (300kg + 150kg = 450kg) and oil palm (2000kg) kept separate!
      expect(allRep.totalRubberNettoGram, 450000);
      expect(allRep.totalOilPalmNettoGram, 2000000);

      // Sorted descending by net/ha:
      // p1: 3.7M / 1 ha = 3.7M/ha
      // p3 (closed): 2.1M / 1 ha = 2.1M/ha
      // p2: 4.0M / 2 ha = 2.0M/ha
      expect(
        allRep.plotComparisons.map((c) => c.plotId).toList(),
        [p1.plot.id, p3.plot.id, p2.plot.id],
      );
    });
  });

  group('UC-23-T3 & T4 Widget tests', () {
    testWidgets('Negative month renders below zero line and tapping month opens drill-down', (tester) async {
      final months = List.generate(12, (i) {
        final m = i + 1;
        if (m == 2) {
          return const MonthlyNetSummary(
            month: 2,
            incomeRupiah: 500000,
            operationalExpenseRupiah: 800000,
            netIncomeRupiah: -300000,
            investmentRupiah: 0,
            isUpdated: true,
            receipts: [
              ReportReceiptLine(
                plotReceiptId: 'nl-feb',
                plotId: 'p1',
                plotName: 'Kebun Karet',
                commodity: PlotCommodity.rubber,
                dateYmd: '2026-02-10',
                collectorName: 'Toke Ali',
                nettoGram: 50000,
                totalValueRupiah: 1000000,
                ownerShareRupiah: 500000,
                isUnverified: false,
                isUpdated: true,
              ),
            ],
            expenses: [
              ReportExpenseLine(
                expenseId: 'exp-feb',
                plotId: 'p1',
                plotName: 'Kebun Karet',
                category: 'Pupuk',
                payDateYmd: '2026-02-12',
                group: ExpenseGroup.operational,
                totalAmountRupiah: 800000,
                ownerPortionRupiah: 800000,
                paidBy: ExpensePayer.owner,
              ),
            ],
          );
        }
        if (m == 3) {
          return const MonthlyNetSummary(
            month: 3,
            incomeRupiah: 2000000,
            operationalExpenseRupiah: 0,
            netIncomeRupiah: 2000000,
            investmentRupiah: 0,
            isUpdated: false,
            receipts: [],
            expenses: [],
          );
        }
        return MonthlyNetSummary(
          month: m,
          incomeRupiah: 0,
          operationalExpenseRupiah: 0,
          netIncomeRupiah: 0,
          investmentRupiah: 0,
          isUpdated: false,
          receipts: const [],
          expenses: const [],
        );
      });

      final report = OwnerAnnualReport(
        year: 2026,
        distributionMode: ExpenseDistributionMode.cashDate,
        totalIncomeRupiah: 2500000,
        totalOperationalExpenseRupiah: 800000,
        totalNetIncomeRupiah: 1700000,
        totalCashInHandRupiah: 1200000,
        totalInvestmentRupiah: 500000,
        cashVsSpreadDifferenceRupiah: 300000,
        totalRubberNettoGram: 50000,
        totalOilPalmNettoGram: 0,
        pricePendingCount: 1,
        pricePendingGram: 25000,
        unverifiedIncomeRupiah: 500000,
        months: months,
        plotComparisons: const [],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('id'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OwnerNetReportScreen(
              args: const OwnerNetReportArgs(
                ownerAccountId: 'owner-1',
                year: 2026,
              ),
              preloadedReport: report,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Month 2 (negative) renders neg bar BELOW Month 3 (positive) pos bar!
      final negBox = tester.getRect(find.byKey(const Key('chart_neg_bar_2')));
      final posBox = tester.getRect(find.byKey(const Key('chart_pos_bar_3')));
      expect(negBox.top, greaterThanOrEqualTo(posBox.bottom));

      // Investment, unverified, price pending & stock diff notes shown
      expect(find.byKey(const Key('report_investment_row')), findsOneWidget);
      expect(find.byKey(const Key('report_unverified_note')), findsOneWidget);
      expect(find.byKey(const Key('report_price_pending_note')), findsOneWidget);
      expect(find.byKey(const Key('report_stock_diff_note')), findsOneWidget);

      // Tap month 2 bar -> navigates to MonthDrilldownScreen with receipt & expense
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('chart_month_bar_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('chart_month_bar_2')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('month_drilldown_screen')), findsOneWidget);
      expect(find.byKey(const Key('drilldown_receipt_nl-feb')), findsOneWidget);
      expect(find.byKey(const Key('drilldown_expense_exp-feb')), findsOneWidget);
    });
  });
}
