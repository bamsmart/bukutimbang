import 'dart:convert';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/points/domain/points_calculator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:uuid/uuid.dart';

/// Owner responsiveness summary shown alongside worker points without a score
/// number ("janji pemilik", `UC-32`).
class OwnerPromiseSummary {
  final int remittancesConfirmedWithin3Days;
  final int totalRemittancesConfirmed;
  final int questionsAnsweredWithin3Days;
  final int totalQuestionsAnswered;

  const OwnerPromiseSummary({
    required this.remittancesConfirmedWithin3Days,
    required this.totalRemittancesConfirmed,
    required this.questionsAnsweredWithin3Days,
    required this.totalQuestionsAnswered,
  });
}

/// A worker's reason for a late record (`pengecualian_poin`).
class LateExcuse {
  final String id;
  final ReportingHabit habit;
  final String tableName;
  final String rowId;
  final String reason;
  final bool isAccepted;
  final bool isRejected;

  const LateExcuse({
    required this.id,
    required this.habit,
    required this.tableName,
    required this.rowId,
    required this.reason,
    this.isAccepted = false,
    this.isRejected = false,
  });

  bool get isWaiting => !isAccepted && !isRejected;

  bool matches(HabitObligationDetail d) =>
      habit == d.habit &&
      tableName == d.excuseTableName &&
      rowId == d.excuseKeyRowId;
}

/// Complete view model for "Poin saya" (worker) and "Poin penggarap" (owner).
class TenancyPointsReport {
  final String plotId;
  final String plotName;
  final String tenancyId;
  final String workerName;
  final bool workerHasAccount;
  final bool ownerFarmsOwnPlot;
  final String monthYm;
  final bool isClosed;
  final MonthlyHabitsInput habits;
  final MonthlyPointsResult result;
  final List<HabitObligationDetail> details;
  final OwnerPromiseSummary ownerPromise;
  final int? achievementPercent;
  final bool suggestRelaxation;
  final String? bonusExpenseId;
  final String? declineReason;

  const TenancyPointsReport({
    required this.plotId,
    required this.plotName,
    required this.tenancyId,
    required this.workerName,
    required this.workerHasAccount,
    required this.ownerFarmsOwnPlot,
    required this.monthYm,
    required this.isClosed,
    required this.habits,
    required this.result,
    required this.details,
    required this.ownerPromise,
    this.achievementPercent,
    required this.suggestRelaxation,
    this.bonusExpenseId,
    this.declineReason,
  });

  /// Points are hidden if worker has no account or owner farms own plot.
  bool get shouldDisplayPoints => workerHasAccount && !ownerFarmsOwnPlot;
}

/// A plot/tenancy needing a Monday weekly check-in ("belum ada kabar minggu lalu").
class PendingWeeklyCheckinItem {
  final String plotId;
  final String plotName;
  final String tenancyId;
  final String weekMondayYmd;

  const PendingWeeklyCheckinItem({
    required this.plotId,
    required this.plotName,
    required this.tenancyId,
    required this.weekMondayYmd,
  });
}

/// Offline-first repository for UC-32 (`Poin rajin dan bonus penggarap`).
class PointsRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final Uuid _uuid;

  PointsRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    Uuid? uuid,
  })  : _db = db,
        _clock = clock,
        _uuid = uuid ?? const Uuid();

  /// Lists active tenancies for [workerAccountId] that had NO harvest and NO
  /// `kabar_panen` in [weekMondayYmd] (`UC-32-T3`: plots that already recorded
  /// a harvest are NOT asked).
  Future<List<PendingWeeklyCheckinItem>> listPendingWeeklyCheckins({
    required String workerAccountId,
    required String weekMondayYmd,
  }) async {
    final weekStart = DateTime.parse('${weekMondayYmd}T00:00:00Z');
    final weekEndYmd = _fmtYmd(weekStart.add(const Duration(days: 6)));

    final tenancies = await _db.getAll(
      '''
      SELECT g.id AS garapan_id, g.lahan_id, l.nama AS nama_lahan
      FROM garapan g
      INNER JOIN lahan l ON l.id = g.lahan_id
      WHERE g.penggarap_akun_id = ?
        AND g.status = 'aktif'
        AND l.status = 'aktif'
        AND g.mulai <= ?
      ORDER BY l.nama ASC
      ''',
      [workerAccountId, weekMondayYmd],
    );

    final pending = <PendingWeeklyCheckinItem>[];
    for (final t in tenancies) {
      final tenancyId = t['garapan_id'] as String;
      final plotId = t['lahan_id'] as String;

      final harvest = await _db.getOptional(
        '''
        SELECT id FROM panen
        WHERE garapan_id = ?
          AND substr(waktu, 1, 10) >= ?
          AND substr(waktu, 1, 10) <= ?
        LIMIT 1
        ''',
        [tenancyId, weekMondayYmd, weekEndYmd],
      );
      if (harvest != null) continue;

      final kabar = await _db.getOptional(
        '''
        SELECT id FROM kabar_panen
        WHERE garapan_id = ? AND minggu = ?
        LIMIT 1
        ''',
        [tenancyId, weekMondayYmd],
      );
      if (kabar != null) continue;

      pending.add(
        PendingWeeklyCheckinItem(
          plotId: plotId,
          plotName: (t['nama_lahan'] as String?) ?? '',
          tenancyId: tenancyId,
          weekMondayYmd: weekMondayYmd,
        ),
      );
    }
    return pending;
  }

  /// Records a 2-tap "Tidak panen" weekly report (`kabar_panen`), completely
  /// offline (`UC-32-T3`, K3).
  ///
  /// - If a collector-linked `nota_lahan` exists in that week, automatically
  ///   creates a `pemeriksaan` (`kabar_panen_id`) so the report is not counted
  ///   on-time until explained.
  /// - If this is the 3rd consecutive "tidak panen" week, inserts an owner
  ///   notification (`pemberitahuan`) listing the reasons.
  Future<({String kabarId, bool contradictionFlagged, bool threeWeekAlertCreated})>
      submitNoHarvestReport({
    required String plotId,
    required String tenancyId,
    required String weekMondayYmd,
    required NoHarvestReason reason,
    required String actorAccountId,
    required String deviceCode,
    String? note,
  }) async {
    final nowIso = _clock.nowIsoUtc();
    final kabarId = _uuid.v4();
    final weekStart = DateTime.parse('${weekMondayYmd}T00:00:00Z');
    final weekEndYmd = _fmtYmd(weekStart.add(const Duration(days: 6)));

    final collectorReceipt = await _db.getOptional(
      '''
      SELECT id FROM nota_lahan
      WHERE garapan_id = ?
        AND nota_id IS NOT NULL
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND tanggal >= ?
        AND tanggal <= ?
      LIMIT 1
      ''',
      [tenancyId, weekMondayYmd, weekEndYmd],
    );
    final contradiction = collectorReceipt != null;

    // Check previous 2 weeks for 3-consecutive-no-harvest alert to owner.
    final prevWeek1 = _fmtYmd(weekStart.subtract(const Duration(days: 7)));
    final prevWeek2 = _fmtYmd(weekStart.subtract(const Duration(days: 14)));
    final prevReports = await _db.getAll(
      '''
      SELECT minggu, alasan FROM kabar_panen
      WHERE garapan_id = ? AND minggu IN (?, ?)
      ''',
      [tenancyId, prevWeek1, prevWeek2],
    );
    final isThreeConsecutive = prevReports.length >= 2;
    final plotRow = await _db.getOptional(
      'SELECT pemilik_akun_id, nama FROM lahan WHERE id = ?',
      [plotId],
    );

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO kabar_panen
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           minggu, alasan, catatan)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          kabarId,
          nowIso,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          weekMondayYmd,
          reason.dbValue,
          note?.trim(),
        ],
      );

      if (contradiction) {
        await tx.execute(
          '''
          INSERT INTO pemeriksaan
            (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
             nota_lahan_id, kabar_panen_id, jenis, pesan)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            _uuid.v4(),
            nowIso,
            actorAccountId,
            deviceCode,
            plotId,
            tenancyId,
            collectorReceipt['id'],
            kabarId,
            'kabar_tidak_panen_ada_nota',
            'Kabar tidak panen pada minggu $weekMondayYmd, tetapi ada nota pengepul pada minggu yang sama.',
          ],
        );
      }

      if (isThreeConsecutive && plotRow != null) {
        final ownerId = plotRow['pemilik_akun_id'] as String?;
        final plotName = (plotRow['nama'] as String?) ?? '';
        if (ownerId != null && ownerId.isNotEmpty) {
          final reasons = [
            ...prevReports.map((r) => r['alasan'] as String? ?? ''),
            reason.dbValue,
          ].join(', ');
          await tx.execute(
            '''
            INSERT INTO pemberitahuan
              (id, dibuat_pada, dibuat_oleh, kode_hp, akun_id, jenis, judul, isi, rute)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            ''',
            [
              _uuid.v4(),
              nowIso,
              actorAccountId,
              deviceCode,
              ownerId,
              'kabar_tidak_panen_3_minggu',
              'Tiga minggu tidak panen',
              'Kebun $plotName tidak panen 3 minggu berturut-turut ($reasons).',
              '/owner/plots/points/$tenancyId',
            ],
          );
        }
      }
    });

    return (
      kabarId: kabarId,
      contradictionFlagged: contradiction,
      threeWeekAlertCreated: isThreeConsecutive && plotRow != null,
    );
  }

  /// Fixed id for a weekly report, because a missed week has no row yet.
  static String weeklyExcuseRowId(String tenancyId, String weekMondayYmd) =>
      const Uuid().v5(Namespace.url.value, 'kabar/$tenancyId/$weekMondayYmd');

  /// Lists all excuses of a tenancy, newest first.
  Future<List<LateExcuse>> listExcuses(String tenancyId) async {
    final rows = await _db.getAll(
      '''
      SELECT * FROM pengecualian_poin
      WHERE garapan_id = ? ORDER BY dibuat_pada DESC
      ''',
      [tenancyId],
    );
    return [
      for (final r in rows)
        for (final habit in ReportingHabit.values)
          if (habit.dbValue == r['kebiasaan'])
            LateExcuse(
              id: r['id'] as String,
              habit: habit,
              tableName: r['tabel'] as String,
              rowId: r['baris_id'] as String,
              reason: r['alasan'] as String,
              isAccepted: r['diterima_pada'] != null,
              isRejected: r['ditolak_pada'] != null,
            ),
    ];
  }

  /// Submits a late-reporting excuse (`pengecualian_poin`) by the worker.
  Future<String> submitExcuse({
    required String plotId,
    required String tenancyId,
    required ReportingHabit habit,
    required String tableName,
    required String rowId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (reason.trim().isEmpty) throw ArgumentError('Alasan wajib diisi');
    final id = _uuid.v4();
    final now = _clock.nowIsoUtc();
    final plot = await _db.getOptional(
      'SELECT nama, pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO pengecualian_poin
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           kebiasaan, tabel, baris_id, alasan)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          habit.dbValue,
          tableName,
          rowId,
          reason.trim(),
        ],
      );
      final ownerId = plot?['pemilik_akun_id'] as String?;
      if (ownerId == null) return;
      await tx.execute(
        '''
        INSERT INTO pemberitahuan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          akun_id, jenis, judul, isi, rute, dibaca_pada
        ) VALUES (?, ?, ?, ?, ?, 'alasan_terlambat', ?, ?, ?, NULL)
        ''',
        [
          _uuid.v4(),
          now,
          actorAccountId,
          deviceCode,
          ownerId,
          'Alasan terlambat • ${plot!['nama']}',
          'Penggarap menulis alasan. Buka untuk menjawabnya.',
          '/owner/plots/points/$tenancyId',
        ],
      );
    });
    return id;
  }

  /// Owner accepts or rejects a worker's late excuse (`pengecualian_poin`).
  Future<void> respondToExcuse({
    required String excuseId,
    required bool accept,
    required String actorAccountId,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT p.id, l.pemilik_akun_id
      FROM pengecualian_poin p
      INNER JOIN lahan l ON l.id = p.lahan_id
      WHERE p.id = ?
      ''',
      [excuseId],
    );
    if (row == null || row['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik lahan yang boleh menilai alasan.');
    }
    final nowIso = _clock.nowIsoUtc();
    if (accept) {
      await _db.execute(
        'UPDATE pengecualian_poin SET diterima_pada = ?, ditolak_pada = NULL WHERE id = ?',
        [nowIso, excuseId],
      );
    } else {
      await _db.execute(
        'UPDATE pengecualian_poin SET ditolak_pada = ?, diterima_pada = NULL WHERE id = ?',
        [nowIso, excuseId],
      );
    }
  }

  /// Saves a monthly bonus rule (`aturan_bonus`) — owner-only.
  /// When changed mid-month, takes effect starting the NEXT month (`UC-32-T6`).
  Future<String> saveBonusRule({
    required String plotId,
    required String tenancyId,
    required int bonusMaxRupiah,
    required String currentMonthYm,
    required String actorAccountId,
    required String deviceCode,
    bool effectiveImmediatelyForFirstRule = false,
  }) async {
    final plot = await _db.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plot == null || plot['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik lahan yang boleh mengatur bonus.');
    }

    final existing = await _db.getOptional(
      'SELECT id FROM aturan_bonus WHERE garapan_id = ? LIMIT 1',
      [tenancyId],
    );
    final effectiveFrom = (existing == null && effectiveImmediatelyForFirstRule)
        ? currentMonthYm
        : nextMonthYm(currentMonthYm);

    final id = _uuid.v4();
    await _db.execute(
      '''
      INSERT INTO aturan_bonus
        (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
         berlaku_dari, bonus_maks)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        id,
        _clock.nowIsoUtc(),
        actorAccountId,
        deviceCode,
        plotId,
        tenancyId,
        effectiveFrom,
        bonusMaxRupiah < 0 ? 0 : bonusMaxRupiah,
      ],
    );
    return effectiveFrom;
  }

  /// Evaluates obligations and timeliness for [tenancyId] in [monthYm] (`UC-32-T2`).
  ///
  /// Enforces owner isolation when [viewerOwnerAccountId] is provided (K8):
  /// returns `null` if the plot does not belong to [viewerOwnerAccountId].
  Future<TenancyPointsReport?> evaluateTenancyMonth({
    required String tenancyId,
    required String monthYm,
    String? viewerOwnerAccountId,
    bool deviceClockFlaggedWrong = false,
    Map<String, String> serverReceivedTimestamps = const {},
    int? achievementPercentOverride,
    bool lowYieldReasonAccepted = false,
    bool isWaitingSaleR15 = false,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT
        g.id AS garapan_id, g.lahan_id, g.penggarap_akun_id, g.nama_penggarap,
        g.cara_bayar, g.mulai, g.berhenti,
        l.pemilik_akun_id, l.nama AS nama_lahan, l.batas_hari_setor, l.istirahat_sampai
      FROM garapan g
      INNER JOIN lahan l ON l.id = g.lahan_id
      WHERE g.id = ?
      ''',
      [tenancyId],
    );
    if (row == null) return null;

    final ownerAccountId = row['pemilik_akun_id'] as String?;
    // K8: Another owner can NEVER view this tenancy's points.
    if (viewerOwnerAccountId != null && ownerAccountId != viewerOwnerAccountId) {
      return null;
    }

    final plotId = row['lahan_id'] as String;
    final workerAccountId = row['penggarap_akun_id'] as String?;
    final workerHasAccount =
        workerAccountId != null && workerAccountId.isNotEmpty;
    final ownerFarmsOwnPlot =
        workerHasAccount && workerAccountId == ownerAccountId;
    final payMode = (row['cara_bayar'] as String?) ?? 'lewat_penggarap';
    final remitLimitDays = (row['batas_hari_setor'] as int?) ?? 7;
    final tenancyStartYmd = (row['mulai'] as String?) ?? '1970-01-01';
    final tenancyEndYmd = row['berhenti'] as String?;
    final restingUntilYmd = row['istirahat_sampai'] as String?;

    // Check accepted excuses (`pengecualian_poin`) -> excluded from `wajib`.
    final excuseRows = await _db.getAll(
      '''
      SELECT kebiasaan, tabel, baris_id
      FROM pengecualian_poin
      WHERE garapan_id = ? AND diterima_pada IS NOT NULL
      ''',
      [tenancyId],
    );
    final excusedKeys = excuseRows
        .map((e) => '${e['kebiasaan']}|${e['tabel']}|${e['baris_id']}')
        .toSet();

    // Open or rejected inspections block timeliness of referenced records.
    final inspectionRows = await _db.getAll(
      '''
      SELECT id, dibuat_pada, nota_lahan_id, kabar_panen_id,
             dijelaskan_pada, penjelasan_ditolak_pada
      FROM pemeriksaan
      WHERE garapan_id = ?
      ''',
      [tenancyId],
    );
    final blockedReceiptIds = <String>{};
    final blockedKabarIds = <String>{};
    var hasOpenInspection = false;
    for (final ins in inspectionRows) {
      final unexplained = ins['dijelaskan_pada'] == null ||
          ins['penjelasan_ditolak_pada'] != null;
      if (unexplained) {
        hasOpenInspection = true;
        final nlId = ins['nota_lahan_id'] as String?;
        final kpId = ins['kabar_panen_id'] as String?;
        if (nlId != null) blockedReceiptIds.add(nlId);
        if (kpId != null) blockedKabarIds.add(kpId);
      }
    }

    final details = <HabitObligationDetail>[];

    // 1. KABAR MINGGUAN (full active weeks whose Monday-after falls in monthYm)
    final fullWeeks = eligibleFullWeeksForMonth(
      monthYm: monthYm,
      tenancyStartYmd: tenancyStartYmd,
      tenancyEndYmd: tenancyEndYmd,
      restingUntilYmd: restingUntilYmd,
    );
    var kabarOnTime = 0;
    var kabarRequired = 0;
    for (final weekMon in fullWeeks) {
      final weekExcuseId = weeklyExcuseRowId(tenancyId, weekMon);
      if (excusedKeys.contains('kabar|kabar_panen|$weekExcuseId')) continue;
      kabarRequired++;
      final monDate = DateTime.parse('${weekMon}T00:00:00Z');
      final sunYmd = _fmtYmd(monDate.add(const Duration(days: 6)));
      final deadlineMonYmd = _fmtYmd(monDate.add(const Duration(days: 7)));

      final harvestInWeek = await _db.getOptional(
        '''
        SELECT id FROM panen
        WHERE garapan_id = ?
          AND substr(waktu, 1, 10) >= ?
          AND substr(waktu, 1, 10) <= ?
        LIMIT 1
        ''',
        [tenancyId, weekMon, sunYmd],
      );
      var onTime = false;
      String rowId = weekMon;
      String tableName = 'kabar_panen';
      if (harvestInWeek != null) {
        onTime = true;
        rowId = harvestInWeek['id'] as String;
        tableName = 'panen';
      } else {
        final kabar = await _db.getOptional(
          '''
          SELECT id, dibuat_pada
          FROM kabar_panen
          WHERE garapan_id = ? AND minggu = ?
          LIMIT 1
          ''',
          [tenancyId, weekMon],
        );
        if (kabar != null && !blockedKabarIds.contains(kabar['id'])) {
          final ts = _effectiveTimestamp(
            kabar,
            deviceClockFlaggedWrong: deviceClockFlaggedWrong,
            serverReceivedTimestamps: serverReceivedTimestamps,
          );
          if (ts.substring(0, 10).compareTo(deadlineMonYmd) <= 0) {
            onTime = true;
          }
          rowId = kabar['id'] as String;
        }
      }
      if (onTime) kabarOnTime++;
      details.add(
        HabitObligationDetail(
          habit: ReportingHabit.kabar,
          tableName: tableName,
          rowId: rowId,
          dateYmd: weekMon,
          isOnTime: onTime,
          summary: 'Kabar minggu $weekMon',
          excuseRowId: weekExcuseId,
        ),
      );
    }

    // 2. PANEN LANGSUNG DICATAT (same day + app-camera photo)
    final harvestRows = await _db.getAll(
      '''
      SELECT id, waktu, dibuat_pada, foto_path, alasan_belakangan
      FROM panen
      WHERE garapan_id = ? AND substr(waktu, 1, 7) = ?
      ORDER BY waktu ASC
      ''',
      [tenancyId, monthYm],
    );
    var panenOnTime = 0;
    var panenRequired = 0;
    for (final h in harvestRows) {
      final id = h['id'] as String;
      if (excusedKeys.contains('panen|panen|$id')) continue;
      panenRequired++;
      final harvestDate = (h['waktu'] as String).substring(0, 10);
      final recordedTs = _effectiveTimestamp(
        h,
        deviceClockFlaggedWrong: deviceClockFlaggedWrong,
        serverReceivedTimestamps: serverReceivedTimestamps,
      );
      final recordedDate = recordedTs.substring(0, 10);
      final hasPhoto = ((h['foto_path'] as String?) ?? '').isNotEmpty;
      final isLateFlag = ((h['alasan_belakangan'] as String?) ?? '').isNotEmpty;
      final onTime =
          recordedDate.compareTo(harvestDate) <= 0 && hasPhoto && !isLateFlag;
      if (onTime) panenOnTime++;
      details.add(
        HabitObligationDetail(
          habit: ReportingHabit.panen,
          tableName: 'panen',
          rowId: id,
          dateYmd: harvestDate,
          isOnTime: onTime,
          summary: 'Panen $harvestDate',
        ),
      );
    }

    // 3. PENJUALAN LANGSUNG DILAPORKAN (<= 1 day after receipt date + photo;
    //    collector receipts (`nota_id != null`) are automatically on-time)
    final receiptRows = await _db.getAll(
      '''
      SELECT nl.id, nl.nota_id, nl.nota_luar_id, nl.tanggal, nl.dibuat_pada,
             nl.nilai, nl.bagian_pemilik, nlu.foto_path
      FROM nota_lahan nl
      LEFT JOIN nota_luar nlu ON nlu.id = nl.nota_luar_id
      WHERE nl.garapan_id = ?
        AND nl.dibatalkan_pada IS NULL
        AND nl.ditolak_penggarap_pada IS NULL
      ORDER BY nl.tanggal ASC
      ''',
      [tenancyId],
    );
    var jualOnTime = 0;
    var jualRequired = 0;
    var setorOnTime = 0;
    var setorRequired = 0;

    for (final r in receiptRows) {
      final id = r['id'] as String;
      final dateYmd = r['tanggal'] as String;
      final dateUtc = DateTime.parse('${dateYmd}T00:00:00Z');
      final saleDeadline = _fmtYmd(
        dateUtc.add(const Duration(days: PointsConfig.saleReportDeadlineDays)),
      );

      if (saleDeadline.startsWith(monthYm) &&
          !excusedKeys.contains('jual|nota_lahan|$id')) {
        jualRequired++;
        final isFromCollector = r['nota_id'] != null;
        final blocked = blockedReceiptIds.contains(id);
        bool onTime;
        if (isFromCollector && !blocked) {
          onTime = true;
        } else {
          final recordedDate = _effectiveTimestamp(
            r,
            deviceClockFlaggedWrong: deviceClockFlaggedWrong,
            serverReceivedTimestamps: serverReceivedTimestamps,
          ).substring(0, 10);
          final hasPhoto = ((r['foto_path'] as String?) ?? '').isNotEmpty;
          onTime = !blocked &&
              hasPhoto &&
              recordedDate.compareTo(saleDeadline) <= 0;
        }
        if (onTime) jualOnTime++;
        details.add(
          HabitObligationDetail(
            habit: ReportingHabit.jual,
            tableName: 'nota_lahan',
            rowId: id,
            dateYmd: dateYmd,
            isOnTime: onTime,
            summary: 'Penjualan $dateYmd',
          ),
        );
      }

      // 4. SETOR TEPAT WAKTU (skipped when cara_bayar == 'terpisah' or price pending)
      final ownerShare = (r['bagian_pemilik'] as int?) ?? 0;
      if (payMode != 'terpisah' && r['nilai'] != null && ownerShare > 0) {
        final remitDeadline = _fmtYmd(
          dateUtc.add(Duration(days: remitLimitDays)),
        );
        if (remitDeadline.startsWith(monthYm) &&
            !excusedKeys.contains('setor|nota_lahan|$id')) {
          setorRequired++;
          // Sum valid remittances linked to this receipt; evaluate by SEND date
          // (`s.dibuat_pada`), NOT owner confirmation date (K5)!
          final remitRows = await _db.getAll(
            '''
            SELECT s.id, s.dibuat_pada, s.status, sn.jumlah
            FROM setoran_nota sn
            INNER JOIN setoran s ON s.id = sn.setoran_id
            WHERE sn.nota_lahan_id = ?
            ''',
            [id],
          );
          var validSentTotal = 0;
          String? latestSentDate;
          var hasDisputedOrCancelled = false;
          for (final rem in remitRows) {
            final st = rem['status'] as String? ?? '';
            if (st == 'berselisih' || st == 'dibatalkan') {
              hasDisputedOrCancelled = true;
              continue;
            }
            if (st == 'dikirim' || st == 'diterima') {
              validSentTotal += (rem['jumlah'] as int?) ?? 0;
              final sentDate = _effectiveTimestamp(
                rem,
                deviceClockFlaggedWrong: deviceClockFlaggedWrong,
                serverReceivedTimestamps: serverReceivedTimestamps,
              ).substring(0, 10);
              if (latestSentDate == null ||
                  sentDate.compareTo(latestSentDate) > 0) {
                latestSentDate = sentDate;
              }
            }
          }
          final onTime = !hasDisputedOrCancelled &&
              validSentTotal >= ownerShare &&
              latestSentDate != null &&
              latestSentDate.compareTo(remitDeadline) <= 0;
          if (onTime) setorOnTime++;
          details.add(
            HabitObligationDetail(
              habit: ReportingHabit.setor,
              tableName: 'nota_lahan',
              rowId: id,
              dateYmd: dateYmd,
              isOnTime: onTime,
              summary: 'Setor nota $dateYmd',
            ),
          );
        }
      }
    }

    // 5. PEKERJAAN KEBUN (done within 7 days of planned date + photo)
    final taskRows = await _db.getAll(
      '''
      SELECT id, pekerjaan, rencana, selesai, status, foto_path
      FROM kegiatan_kebun
      WHERE lahan_id = ?
        AND status NOT IN ('ditunda', 'dilewati')
      ORDER BY rencana ASC
      ''',
      [plotId],
    );
    var kerjaOnTime = 0;
    var kerjaRequired = 0;
    for (final tk in taskRows) {
      final id = tk['id'] as String;
      final planYmd = tk['rencana'] as String;
      final deadlineYmd = _fmtYmd(
        DateTime.parse('${planYmd}T00:00:00Z').add(
          const Duration(days: PointsConfig.workCompletionDeadlineDays),
        ),
      );
      if (!deadlineYmd.startsWith(monthYm)) continue;
      if (excusedKeys.contains('kerja|kegiatan_kebun|$id')) continue;
      kerjaRequired++;
      final doneDate = (tk['selesai'] as String?)?.substring(0, 10);
      final hasPhoto = ((tk['foto_path'] as String?) ?? '').isNotEmpty;
      final onTime = tk['status'] == 'selesai' &&
          doneDate != null &&
          doneDate.compareTo(deadlineYmd) <= 0 &&
          hasPhoto;
      if (onTime) kerjaOnTime++;
      details.add(
        HabitObligationDetail(
          habit: ReportingHabit.kerja,
          tableName: 'kegiatan_kebun',
          rowId: id,
          dateYmd: planYmd,
          isOnTime: onTime,
          summary: '${tk['pekerjaan']} ($planYmd)',
        ),
      );
    }

    // 6. MENJAWAB PERTANYAAN (explained within 2 days, not rejected)
    var jawabOnTime = 0;
    var jawabRequired = 0;
    for (final ins in inspectionRows) {
      final id = ins['id'] as String;
      final askedYmd = (ins['dibuat_pada'] as String).substring(0, 10);
      final deadlineYmd = _fmtYmd(
        DateTime.parse('${askedYmd}T00:00:00Z').add(
          const Duration(days: PointsConfig.questionAnswerDeadlineDays),
        ),
      );
      if (!deadlineYmd.startsWith(monthYm)) continue;
      if (excusedKeys.contains('jawab|pemeriksaan|$id')) continue;
      jawabRequired++;
      final answered = ins['dijelaskan_pada'] as String?;
      final rejected = ins['penjelasan_ditolak_pada'] as String?;
      final onTime = answered != null &&
          rejected == null &&
          answered.substring(0, 10).compareTo(deadlineYmd) <= 0;
      if (onTime) jawabOnTime++;
      details.add(
        HabitObligationDetail(
          habit: ReportingHabit.jawab,
          tableName: 'pemeriksaan',
          rowId: id,
          dateYmd: askedYmd,
          isOnTime: onTime,
          summary: 'Pertanyaan $askedYmd',
        ),
      );
    }

    // Effective bonus rule for `monthYm`
    final bonusRule = await _db.getOptional(
      '''
      SELECT bonus_maks FROM aturan_bonus
      WHERE garapan_id = ? AND berlaku_dari <= ?
      ORDER BY berlaku_dari DESC, dibuat_pada DESC
      LIMIT 1
      ''',
      [tenancyId, monthYm],
    );
    final bonusMax = (bonusRule?['bonus_maks'] as int?) ?? 0;

    // Check if month is already closed in `poin_bulanan` (immutable once closed!)
    final closedRow = await _db.getOptional(
      '''
      SELECT nilai, bonus_maks, bonus, status, biaya_kebun_id, alasan
      FROM poin_bulanan
      WHERE garapan_id = ? AND bulan = ?
      LIMIT 1
      ''',
      [tenancyId, monthYm],
    );

    final habits = MonthlyHabitsInput(
      kabar: HabitTally(onTime: kabarOnTime, required: kabarRequired),
      panen: HabitTally(onTime: panenOnTime, required: panenRequired),
      jual: HabitTally(onTime: jualOnTime, required: jualRequired),
      setor: HabitTally(onTime: setorOnTime, required: setorRequired),
      kerja: HabitTally(onTime: kerjaOnTime, required: kerjaRequired),
      jawab: HabitTally(onTime: jawabOnTime, required: jawabRequired),
    );

    final liveResult = calculateMonthlyPointsAndBonusR16(
      habits: habits,
      bonusMaxRupiah: bonusMax,
      hasOpenInspection: hasOpenInspection,
      achievementPercent: achievementPercentOverride,
      lowYieldReasonAccepted: lowYieldReasonAccepted,
      isWaitingSaleR15: isWaitingSaleR15,
    );

    final finalResult = closedRow == null
        ? liveResult
        : MonthlyPointsResult(
            score: closedRow['nilai'] as int?,
            tier: tierForDiligenceScore(closedRow['nilai'] as int?),
            bonusMaxRupiah: (closedRow['bonus_maks'] as int?) ?? 0,
            bonusRupiah: (closedRow['bonus'] as int?) ?? 0,
            bonusStatus: MonthlyBonusStatus.fromDb(
              closedRow['status'] as String?,
            ),
            habitBp: liveResult.habitBp,
          );

    // Owner promise stats ("janji pemilik", without score numbers)
    final ownerPromise = await _loadOwnerPromise(tenancyId);

    // Recent closed months for 3-month >= 90 relaxation suggestion
    final recentClosed = await _db.getAll(
      '''
      SELECT nilai, status FROM poin_bulanan
      WHERE garapan_id = ? AND bulan <= ?
      ORDER BY bulan DESC
      LIMIT 3
      ''',
      [tenancyId, monthYm],
    );
    final suggestRelax = shouldSuggestRelaxation(
      recentClosed
          .map(
            (r) => (
              score: r['nilai'] as int?,
              hadOpenInspection: (r['status'] as String?) == 'ditahan',
            ),
          )
          .toList(growable: false),
    );

    return TenancyPointsReport(
      plotId: plotId,
      plotName: (row['nama_lahan'] as String?) ?? '',
      tenancyId: tenancyId,
      workerName: (row['nama_penggarap'] as String?) ?? '',
      workerHasAccount: workerHasAccount,
      ownerFarmsOwnPlot: ownerFarmsOwnPlot,
      monthYm: monthYm,
      isClosed: closedRow != null,
      habits: habits,
      result: finalResult,
      details: details,
      ownerPromise: ownerPromise,
      achievementPercent: achievementPercentOverride,
      suggestRelaxation: suggestRelax,
      bonusExpenseId: closedRow?['biaya_kebun_id'] as String?,
      declineReason: closedRow?['alasan'] as String?,
    );
  }

  /// Closes a month's points idempotently (used by local tests and mirrors the
  /// server-side 8th-of-month job). Calling it twice does NOT create 2 rows
  /// and does NOT mutate an already-closed score.
  Future<TenancyPointsReport> closeMonthIdempotent({
    required String tenancyId,
    required String monthYm,
    required String actorAccountId,
    required String deviceCode,
    int? achievementPercentOverride,
    bool lowYieldReasonAccepted = false,
    bool isWaitingSaleR15 = false,
  }) async {
    final existing = await _db.getOptional(
      'SELECT id FROM poin_bulanan WHERE garapan_id = ? AND bulan = ?',
      [tenancyId, monthYm],
    );
    if (existing != null) {
      return (await evaluateTenancyMonth(
        tenancyId: tenancyId,
        monthYm: monthYm,
        achievementPercentOverride: achievementPercentOverride,
        lowYieldReasonAccepted: lowYieldReasonAccepted,
        isWaitingSaleR15: isWaitingSaleR15,
      ))!;
    }

    final report = (await evaluateTenancyMonth(
      tenancyId: tenancyId,
      monthYm: monthYm,
      achievementPercentOverride: achievementPercentOverride,
      lowYieldReasonAccepted: lowYieldReasonAccepted,
      isWaitingSaleR15: isWaitingSaleR15,
    ))!;

    final breakdownJson = jsonEncode({
      for (final h in ReportingHabit.values)
        h.dbValue: {
          'tepat': report.habits.tallyFor(h).onTime,
          'wajib': report.habits.tallyFor(h).required,
        },
    });

    await _db.execute(
      '''
      INSERT INTO poin_bulanan
        (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
         bulan, rincian_json, nilai, bonus_maks, bonus, status)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        _uuid.v4(),
        _clock.nowIsoUtc(),
        actorAccountId,
        deviceCode,
        report.plotId,
        tenancyId,
        monthYm,
        breakdownJson,
        report.result.score,
        report.result.bonusMaxRupiah,
        report.result.bonusRupiah,
        report.result.bonusStatus.dbValue,
      ],
    );

    return (await evaluateTenancyMonth(
      tenancyId: tenancyId,
      monthYm: monthYm,
      achievementPercentOverride: achievementPercentOverride,
      lowYieldReasonAccepted: lowYieldReasonAccepted,
      isWaitingSaleR15: isWaitingSaleR15,
    ))!;
  }

  /// Pays a pending bonus (`UC-32-T6`, K7):
  /// - Owner-only.
  /// - Atomic transaction inserting `biaya_kebun` (`jenis = 'Bonus'`,
  ///   `porsi_pemilik_bp = 10000`, `dibayar_oleh = 'pemilik'`,
  ///   `golongan = 'operasional'`, `disetujui_pada = now`) and marking
  ///   `poin_bulanan.status = 'dibayar'`.
  /// - Reduces owner's net income in UC-23, NEVER reduces worker share!
  Future<String> payBonus({
    required String tenancyId,
    required String monthYm,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT pb.id, pb.lahan_id, pb.bonus, pb.status, l.pemilik_akun_id
      FROM poin_bulanan pb
      INNER JOIN lahan l ON l.id = pb.lahan_id
      WHERE pb.garapan_id = ? AND pb.bulan = ?
      ''',
      [tenancyId, monthYm],
    );
    if (row == null) {
      throw StateError('Poin bulan $monthYm belum ditutup.');
    }
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik lahan yang boleh membayar bonus.');
    }
    final status = MonthlyBonusStatus.fromDb(row['status'] as String?);
    if (status == MonthlyBonusStatus.held) {
      throw StateError(
        'Bonus masih ditahan sampai pertanyaan/alasan hasil selesai.',
      );
    }
    if (status != MonthlyBonusStatus.pending) {
      throw StateError('Bonus bulan ini tidak dalam status menunggu dibayar.');
    }
    final bonusAmount = (row['bonus'] as int?) ?? 0;
    if (bonusAmount <= 0) {
      throw StateError('Tidak ada nominal bonus untuk dibayar.');
    }

    final nowIso = _clock.nowIsoUtc();
    final todayYmd = _clock.localToday().toIso8601String().substring(0, 10);
    final expenseId = _uuid.v4();

    await _db.writeTransaction((tx) async {
      final fresh = await tx.getOptional(
        'SELECT status FROM poin_bulanan WHERE id = ?',
        [row['id']],
      );
      if (fresh?['status'] != row['status']) {
        throw StateError('Bonus sudah diproses');
      }
      await tx.execute(
        '''
        INSERT INTO biaya_kebun
          (id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id,
           jenis, jumlah, porsi_pemilik_bp, dibayar_oleh, tanggal_bayar,
           tanggal_pakai, golongan, disetujui_pada)
        VALUES (?, ?, ?, ?, ?, ?, 'Bonus', ?, 10000, 'pemilik', ?, ?, 'operasional', ?)
        ''',
        [
          expenseId,
          nowIso,
          actorAccountId,
          deviceCode,
          row['lahan_id'],
          tenancyId,
          bonusAmount,
          todayYmd,
          todayYmd,
          nowIso,
        ],
      );
      await tx.execute(
        '''
        UPDATE poin_bulanan
        SET status = 'dibayar', biaya_kebun_id = ?
        WHERE id = ?
        ''',
        [expenseId, row['id']],
      );
    });

    return expenseId;
  }

  /// Owner declines to give the bonus with an explicit reason (`UC-32-T6`).
  Future<void> declineBonus({
    required String tenancyId,
    required String monthYm,
    required String reason,
    required String actorAccountId,
  }) async {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Alasan tidak memberikan bonus wajib diisi.');
    }
    final row = await _db.getOptional(
      '''
      SELECT pb.id, l.pemilik_akun_id
      FROM poin_bulanan pb
      INNER JOIN lahan l ON l.id = pb.lahan_id
      WHERE pb.garapan_id = ? AND pb.bulan = ?
      ''',
      [tenancyId, monthYm],
    );
    if (row == null || row['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik lahan yang boleh mengubah status bonus.');
    }
    await _db.execute(
      '''
      UPDATE poin_bulanan
      SET status = 'tidak_diberikan', alasan = ?
      WHERE id = ?
      ''',
      [trimmed, row['id']],
    );
  }

  Future<OwnerPromiseSummary> _loadOwnerPromise(String tenancyId) async {
    final remits = await _db.getAll(
      '''
      SELECT dibuat_pada, dikonfirmasi_pada
      FROM setoran
      WHERE garapan_id = ? AND status = 'diterima' AND dikonfirmasi_pada IS NOT NULL
      ''',
      [tenancyId],
    );
    var confirmedFast = 0;
    for (final r in remits) {
      final sent = DateTime.tryParse(r['dibuat_pada'] as String? ?? '');
      final conf = DateTime.tryParse(r['dikonfirmasi_pada'] as String? ?? '');
      if (sent != null &&
          conf != null &&
          conf.difference(sent).inDays <=
              PointsConfig.ownerPromiseDeadlineDays) {
        confirmedFast++;
      }
    }

    final excuses = await _db.getAll(
      '''
      SELECT dibuat_pada, COALESCE(diterima_pada, ditolak_pada) AS dijawab_pada
      FROM pengecualian_poin
      WHERE garapan_id = ? AND (diterima_pada IS NOT NULL OR ditolak_pada IS NOT NULL)
      ''',
      [tenancyId],
    );
    var answeredFast = 0;
    for (final e in excuses) {
      final asked = DateTime.tryParse(e['dibuat_pada'] as String? ?? '');
      final ans = DateTime.tryParse(e['dijawab_pada'] as String? ?? '');
      if (asked != null &&
          ans != null &&
          ans.difference(asked).inDays <=
              PointsConfig.ownerPromiseDeadlineDays) {
        answeredFast++;
      }
    }

    return OwnerPromiseSummary(
      remittancesConfirmedWithin3Days: confirmedFast,
      totalRemittancesConfirmed: remits.length,
      questionsAnsweredWithin3Days: answeredFast,
      totalQuestionsAnswered: excuses.length,
    );
  }

  String _effectiveTimestamp(
    Map<String, dynamic> row, {
    required bool deviceClockFlaggedWrong,
    Map<String, String> serverReceivedTimestamps = const {},
  }) {
    if (deviceClockFlaggedWrong) {
      final id = row['id'] as String?;
      final mapped = id != null ? serverReceivedTimestamps[id] : null;
      if (mapped != null && mapped.isNotEmpty) return mapped;
      final serverTs = row['diterima_server_pada'] as String?;
      if (serverTs != null && serverTs.isNotEmpty) return serverTs;
    }
    return (row['dibuat_pada'] as String?) ?? _clock.nowIsoUtc();
  }

  String _fmtYmd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

final pointsRepositoryProvider = Provider<PointsRepository>((ref) {
  return PointsRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
  );
});
