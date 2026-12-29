import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/owner_reports/domain/net_income.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Offline-first SQLite repository for owner net income reports (`UC-23-T2`).
///
/// Guarantees:
/// - Sum of 12 monthly entries == annual total for income, expense, net & investment.
/// - Sum of individual plot reports == all-plots report (`K4`).
/// - Rubber kg and oil palm kg remain strictly separate.
/// - Closed plots (`berhenti`) remain included in years they had sales or expenses.
/// - Plots are sorted descending by net income per hectare.
class OwnerReportRepository {
  final PowerSyncDatabase _db;

  const OwnerReportRepository({required PowerSyncDatabase db}) : _db = db;

  /// Loads the annual report for [ownerAccountId] in [year], optionally
  /// scoped to a single [plotId] (`null` = all plots owned by [ownerAccountId]).
  Future<OwnerAnnualReport> loadAnnualReport({
    required String ownerAccountId,
    required int year,
    String? plotId,
    ExpenseDistributionMode distributionMode = ExpenseDistributionMode.cashDate,
  }) async {
    final yearPrefix = '${year.toString().padLeft(4, '0')}-';
    final yearLike = '$yearPrefix%';

    final plotRows = plotId != null
        ? await _db.getAll(
            'SELECT * FROM lahan WHERE id = ? AND pemilik_akun_id = ?',
            [plotId, ownerAccountId],
          )
        : await _db.getAll(
            'SELECT * FROM lahan WHERE pemilik_akun_id = ?',
            [ownerAccountId],
          );

    if (plotRows.isEmpty) {
      return _emptyReport(
        year: year,
        plotId: plotId,
        distributionMode: distributionMode,
      );
    }

    final plotMap = <String, _PlotMeta>{
      for (final r in plotRows)
        r['id'] as String: _PlotMeta(
          id: r['id'] as String,
          name: r['nama'] as String,
          commodity: PlotCommodity.fromDbValue(r['komoditas'] as String),
          status: PlotStatus.fromDbValue(r['status'] as String),
          areaM2: r['luas_m2'] as int,
        ),
    };
    final plotIds = plotMap.keys.toList();
    final placeholders = List.filled(plotIds.length, '?').join(',');

    // 1. Load active receipts (`nota_lahan`) for the target year
    final receiptRows = await _db.getAll(
      '''
      SELECT nl.*,
             (SELECT COUNT(*) FROM pemeriksaan p
              WHERE p.nota_lahan_id = nl.id
                AND p.dijelaskan_pada IS NULL) AS open_checks,
             (SELECT COUNT(*) FROM riwayat_perubahan rp
              WHERE rp.tabel = 'nota_lahan'
                AND rp.baris_id = nl.id) AS edit_count
      FROM nota_lahan nl
      WHERE nl.lahan_id IN ($placeholders)
        AND nl.tanggal LIKE ?
        AND nl.dibatalkan_pada IS NULL
        AND nl.ditolak_penggarap_pada IS NULL
        AND nl.ganda_dari_id IS NULL
      ORDER BY nl.tanggal ASC, nl.dibuat_pada ASC
      ''',
      [...plotIds, yearLike],
    );

    // 2. Load approved expenses (`biaya_kebun`) that hit either pay date or use date in year
    final expenseRows = await _db.getAll(
      '''
      SELECT * FROM biaya_kebun
      WHERE lahan_id IN ($placeholders)
        AND disetujui_pada IS NOT NULL
        AND (tanggal_bayar LIKE ? OR tanggal_pakai LIKE ?)
      ORDER BY tanggal_bayar ASC, dibuat_pada ASC
      ''',
      [...plotIds, yearLike, yearLike],
    );

    // 3. Load confirmed remittances for R10 (`setoran`) in year (excluding loan repayments)
    final remittanceRow = await _db.get(
      '''
      SELECT COALESCE(SUM(jumlah - COALESCE(untuk_pinjaman, 0)), 0) AS share_remitted
      FROM setoran
      WHERE lahan_id IN ($placeholders)
        AND status = 'diterima'
        AND COALESCE(dikonfirmasi_pada, dibuat_pada) LIKE ?
      ''',
      [...plotIds, yearLike],
    );
    final confirmedShareRemittances =
        (remittanceRow['share_remitted'] as int?) ?? 0;

    // 4. Load reimbursement payments actually paid by owner in year (`buku_kas`),
    // accounting for `pembalik` reversals.
    final reimbPaidRow = await _db.get(
      '''
      SELECT COALESCE(SUM(
        CASE
          WHEN b.jenis = 'bayar_penggantian' THEN b.jumlah
          WHEN b.jenis = 'pembalik' AND orig.jenis = 'bayar_penggantian' THEN -b.jumlah
          ELSE 0
        END
      ), 0) AS paid_reimb
      FROM buku_kas b
      LEFT JOIN buku_kas orig ON orig.id = b.membalik_id
      WHERE b.buku = 'penggarap_pemilik'
        AND b.lahan_id IN ($placeholders)
        AND b.dibuat_pada LIKE ?
      ''',
      [...plotIds, yearLike],
    );
    final reimbursementPaid = (reimbPaidRow['paid_reimb'] as int?) ?? 0;

    // Monthly accumulators (index 0..11 -> month 1..12)
    final monthIncome = List<int>.filled(12, 0);
    final monthOpExpense = List<int>.filled(12, 0);
    final monthInvestment = List<int>.filled(12, 0);
    final monthUpdated = List<bool>.filled(12, false);
    final monthReceipts = List<List<ReportReceiptLine>>.generate(12, (_) => []);
    final monthExpenses = List<List<ReportExpenseLine>>.generate(12, (_) => []);

    // Per-plot accumulators
    final plotIncome = <String, int>{};
    final plotOpExpense = <String, int>{};
    final plotNettoGram = <String, int>{};
    final plotsWithActivity = <String>{};

    var totalRubberGram = 0;
    var totalOilPalmGram = 0;
    var pricePendingCount = 0;
    var pricePendingGram = 0;
    var unverifiedIncome = 0;

    for (final r in receiptRows) {
      final pid = r['lahan_id'] as String;
      final meta = plotMap[pid]!;
      final dateYmd = r['tanggal'] as String;
      final monthIdx = _monthIndex(dateYmd);
      final nettoGram = (r['netto_gram'] as int?) ?? 0;
      final val = r['nilai'] as int?;
      final ownerShare = r['bagian_pemilik'] as int?;
      final isUnverified =
          ((r['open_checks'] as int?) ?? 0) > 0 ||
          (r['label_sumber'] as String?) == 'dicatat_sendiri';
      final isUpdated = ((r['edit_count'] as int?) ?? 0) > 0;

      plotsWithActivity.add(pid);

      if (val == null || ownerShare == null) {
        pricePendingCount++;
        pricePendingGram += nettoGram;
        continue;
      }

      if (meta.commodity == PlotCommodity.rubber) {
        totalRubberGram += nettoGram;
      } else {
        totalOilPalmGram += nettoGram;
      }

      monthIncome[monthIdx] += ownerShare;
      if (isUpdated) monthUpdated[monthIdx] = true;
      if (isUnverified) unverifiedIncome += ownerShare;

      plotIncome[pid] = (plotIncome[pid] ?? 0) + ownerShare;
      plotNettoGram[pid] = (plotNettoGram[pid] ?? 0) + nettoGram;

      monthReceipts[monthIdx].add(
        ReportReceiptLine(
          plotReceiptId: r['id'] as String,
          plotId: pid,
          plotName: meta.name,
          commodity: meta.commodity,
          dateYmd: dateYmd,
          collectorName: (r['nama_pengepul'] as String?) ?? '',
          nettoGram: nettoGram,
          totalValueRupiah: val,
          ownerShareRupiah: ownerShare,
          isUnverified: isUnverified,
          isUpdated: isUpdated,
        ),
      );
    }

    // Track both cash-basis and spread-basis operational totals to explain stock differences
    var totalCashOpExpense = 0;
    var totalSpreadOpExpense = 0;
    var ownerPaidCashOpExpense = 0;

    for (final e in expenseRows) {
      final pid = e['lahan_id'] as String;
      final meta = plotMap[pid]!;
      final payDate = e['tanggal_bayar'] as String;
      final useDate = e['tanggal_pakai'] as String?;
      final group = ExpenseGroup.fromDbValue(e['golongan'] as String);
      final paidBy = ExpensePayer.fromDbValue(e['dibayar_oleh'] as String);
      final totalAmount = e['jumlah'] as int;
      final ownerPortion = ownerPortionRupiahR8(
        amountRupiah: totalAmount,
        ownerPortionBp: e['porsi_pemilik_bp'] as int,
      );

      final inPayYear = payDate.startsWith(yearPrefix);
      final inUseYear = useDate != null && useDate.startsWith(yearPrefix);

      if (inPayYear || inUseYear) {
        plotsWithActivity.add(pid);
      }

      final line = ReportExpenseLine(
        expenseId: e['id'] as String,
        plotId: pid,
        plotName: meta.name,
        category: e['jenis'] as String,
        payDateYmd: payDate,
        useDateYmd: useDate,
        group: group,
        totalAmountRupiah: totalAmount,
        ownerPortionRupiah: ownerPortion,
        paidBy: paidBy,
      );

      if (group == ExpenseGroup.investment) {
        if (inPayYear) {
          final mIdx = _monthIndex(payDate);
          monthInvestment[mIdx] += ownerPortion;
          monthExpenses[mIdx].add(line);
        }
        continue;
      }

      // Operational expense
      if (inPayYear) {
        totalCashOpExpense += ownerPortion;
        if (paidBy == ExpensePayer.owner) {
          ownerPaidCashOpExpense += totalAmount;
        }
      }
      if (inUseYear) {
        totalSpreadOpExpense += ownerPortion;
      }

      if (distributionMode == ExpenseDistributionMode.cashDate) {
        if (inPayYear) {
          final mIdx = _monthIndex(payDate);
          monthOpExpense[mIdx] += ownerPortion;
          monthExpenses[mIdx].add(line);
          plotOpExpense[pid] = (plotOpExpense[pid] ?? 0) + ownerPortion;
        }
      } else {
        // Spread accrual (`beban merata`): divide by 12 months if `tanggal_pakai` is in year
        if (inUseYear) {
          final parts = spreadAcrossTwelveMonths(ownerPortion);
          for (var m = 0; m < 12; m++) {
            monthOpExpense[m] += parts[m];
            monthExpenses[m].add(line);
          }
          plotOpExpense[pid] = (plotOpExpense[pid] ?? 0) + ownerPortion;
        }
      }
    }

    final months = <MonthlyNetSummary>[];
    var totalIncome = 0;
    var totalOpExpense = 0;
    var totalInvestment = 0;
    for (var m = 0; m < 12; m++) {
      final inc = monthIncome[m];
      final exp = monthOpExpense[m];
      final inv = monthInvestment[m];
      totalIncome += inc;
      totalOpExpense += exp;
      totalInvestment += inv;
      months.add(
        MonthlyNetSummary(
          month: m + 1,
          incomeRupiah: inc,
          operationalExpenseRupiah: exp,
          netIncomeRupiah: inc - exp,
          investmentRupiah: inv,
          isUpdated: monthUpdated[m],
          receipts: monthReceipts[m],
          expenses: monthExpenses[m],
        ),
      );
    }

    // Build plot comparison sorted descending by net income per hectare.
    // Closed plots are included if they had activity in this year (`UC-23`).
    final comparisons = <PlotAnnualComparison>[];
    for (final meta in plotMap.values) {
      final hasActivity = plotsWithActivity.contains(meta.id);
      if (meta.status == PlotStatus.closed && !hasActivity) continue;
      final inc = plotIncome[meta.id] ?? 0;
      final exp = plotOpExpense[meta.id] ?? 0;
      final net = inc - exp;
      comparisons.add(
        PlotAnnualComparison(
          plotId: meta.id,
          plotName: meta.name,
          commodity: meta.commodity,
          status: meta.status,
          areaM2: meta.areaM2,
          incomeRupiah: inc,
          operationalExpenseRupiah: exp,
          netIncomeRupiah: net,
          netPerHectareRupiah: calculateNetPerHectareRupiah(
            netIncomeRupiah: net,
            areaM2: meta.areaM2,
          ),
          nettoGram: plotNettoGram[meta.id] ?? 0,
        ),
      );
    }
    comparisons.sort((a, b) {
      final cmp = b.netPerHectareRupiah.compareTo(a.netPerHectareRupiah);
      if (cmp != 0) return cmp;
      return a.plotName.compareTo(b.plotName);
    });

    final cashInHand = calculateCashInHandR10(
      confirmedRemittancesForShareRupiah: confirmedShareRemittances,
      ownerPaidOperationalExpensesRupiah: ownerPaidCashOpExpense,
      reimbursementPaidByOwnerRupiah: reimbursementPaid,
    );

    return OwnerAnnualReport(
      year: year,
      plotId: plotId,
      distributionMode: distributionMode,
      totalIncomeRupiah: totalIncome,
      totalOperationalExpenseRupiah: totalOpExpense,
      totalNetIncomeRupiah: totalIncome - totalOpExpense,
      totalCashInHandRupiah: cashInHand,
      totalInvestmentRupiah: totalInvestment,
      cashVsSpreadDifferenceRupiah: totalCashOpExpense - totalSpreadOpExpense,
      totalRubberNettoGram: totalRubberGram,
      totalOilPalmNettoGram: totalOilPalmGram,
      pricePendingCount: pricePendingCount,
      pricePendingGram: pricePendingGram,
      unverifiedIncomeRupiah: unverifiedIncome,
      months: months,
      plotComparisons: comparisons,
    );
  }

  int _monthIndex(String ymd) {
    final m = int.parse(ymd.substring(5, 7));
    return (m - 1).clamp(0, 11);
  }

  OwnerAnnualReport _emptyReport({
    required int year,
    String? plotId,
    required ExpenseDistributionMode distributionMode,
  }) {
    return OwnerAnnualReport(
      year: year,
      plotId: plotId,
      distributionMode: distributionMode,
      totalIncomeRupiah: 0,
      totalOperationalExpenseRupiah: 0,
      totalNetIncomeRupiah: 0,
      totalCashInHandRupiah: 0,
      totalInvestmentRupiah: 0,
      cashVsSpreadDifferenceRupiah: 0,
      totalRubberNettoGram: 0,
      totalOilPalmNettoGram: 0,
      pricePendingCount: 0,
      pricePendingGram: 0,
      unverifiedIncomeRupiah: 0,
      months: List.generate(
        12,
        (i) => MonthlyNetSummary(
          month: i + 1,
          incomeRupiah: 0,
          operationalExpenseRupiah: 0,
          netIncomeRupiah: 0,
          investmentRupiah: 0,
          isUpdated: false,
          receipts: const [],
          expenses: const [],
        ),
      ),
      plotComparisons: const [],
    );
  }
}

class _PlotMeta {
  final String id;
  final String name;
  final PlotCommodity commodity;
  final PlotStatus status;
  final int areaM2;

  const _PlotMeta({
    required this.id,
    required this.name,
    required this.commodity,
    required this.status,
    required this.areaM2,
  });
}

final ownerReportRepositoryProvider = Provider<OwnerReportRepository>((ref) {
  return OwnerReportRepository(db: ref.watch(databaseProvider));
});
