import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Repository for UC-17 (`panen`, `panen_nota`, `nota_luar`, `nota_lahan`,
/// `pemeriksaan`, `buku_kas(bagian_pemilik)`, `antrean_foto`, and worker
/// history queries). All reads/writes operate on local SQLite offline-first.
class GardenRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final CashLedger _cashLedger;

  const GardenRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    CashLedger cashLedger = const CashLedger(),
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _cashLedger = cashLedger;

  /// Records a harvest in `panen` (and queues photo + owner alert if `hilang`)
  /// atomically in one transaction (`UC-17-T2`, `T8`, `T9`).
  Future<HarvestRecord> recordHarvest({
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    String? timeIso,
    String? photoPath,
    int? fieldWeightGram,
    String? scalePhotoPath,
    int? unitCount,
    double? lat,
    double? lng,
    bool isMockLocation = false,
    HarvestState state = HarvestState.diKebun,
    String? lateReason,
    String? note,
    bool isPhotoBlurry = false,
  }) async {
    final validation = validateHarvestInput(
      photoPath: photoPath,
      state: state,
      lateReason: lateReason,
      note: note,
      fieldWeightGram: fieldWeightGram,
      unitCount: unitCount,
    );
    if (!validation.isValid) {
      throw ArgumentError('Invalid harvest input: ${validation.errorCode}');
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final eventTime = (timeIso == null || timeIso.trim().isEmpty)
        ? now
        : timeIso.trim();
    final cleanPhoto =
        (photoPath == null || photoPath.trim().isEmpty) ? null : photoPath.trim();
    final cleanScalePhoto =
        (scalePhotoPath == null || scalePhotoPath.trim().isEmpty)
        ? null
        : scalePhotoPath.trim();
    final cleanLateReason =
        (lateReason == null || lateReason.trim().isEmpty) ? null : lateReason.trim();
    final combinedNote = _combineBlurryNote(note, isPhotoBlurry);

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO panen (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, waktu, foto_path,
          berat_kebun_gram, foto_timbangan_path, jumlah_satuan, lat, lng,
          lokasi_tiruan, keadaan, alasan_belakangan, catatan
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          now,
          actorAccountId,
          deviceCode,
          plotId,
          tenancyId,
          eventTime,
          cleanPhoto,
          fieldWeightGram,
          cleanScalePhoto,
          unitCount,
          lat,
          lng,
          isMockLocation ? 1 : 0,
          state.dbValue,
          cleanLateReason,
          combinedNote,
        ],
      );

      for (final path in [?cleanPhoto, ?cleanScalePhoto]) {
        final photoQueueId = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO antrean_foto (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
          ) VALUES (?, ?, ?, ?, 'panen', ?, ?, ?, 0, NULL)
          ''',
          [
            photoQueueId,
            now,
            actorAccountId,
            deviceCode,
            id,
            path,
            'panen/$photoQueueId.jpg',
          ],
        );
      }

      if (state == HarvestState.hilang) {
        await tx.execute(
          '''
          INSERT INTO pemeriksaan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, garapan_id, nota_lahan_id, kabar_panen_id,
            jenis, pesan, dijelaskan_pada, penjelasan,
            penjelasan_ditolak_pada, alasan_ditolak
          ) VALUES (?, ?, ?, ?, ?, ?, NULL, NULL, 'panen_hilang', ?, ?, ?, NULL, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            plotId,
            tenancyId,
            combinedNote ?? 'Panen dilaporkan hilang',
            now,
            combinedNote,
          ],
        );

        await _notifyOwnerHarvestLost(
          tx,
          plotId: plotId,
          now: now,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
        );
      }
    });

    return HarvestRecord(
      id: id,
      plotId: plotId,
      tenancyId: tenancyId,
      timeIso: eventTime,
      photoPath: cleanPhoto,
      fieldWeightGram: fieldWeightGram,
      scalePhotoPath: cleanScalePhoto,
      unitCount: unitCount,
      lat: lat,
      lng: lng,
      isMockLocation: isMockLocation,
      state: state,
      lateReason: cleanLateReason,
      note: combinedNote,
      createdAt: now,
      isUnsynced: cleanPhoto != null,
    );
  }

  Future<void> _notifyOwnerHarvestLost(
    SqliteWriteContext tx, {
    required String plotId,
    required String now,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final plotRow = await tx.getOptional(
      'SELECT pemilik_akun_id, nama FROM lahan WHERE id = ?',
      [plotId],
    );
    final ownerId = plotRow?['pemilik_akun_id'] as String?;
    if (ownerId == null || ownerId == actorAccountId) return;
    final plotName = (plotRow?['nama'] as String?) ?? '';
    await _insertNotification(
      tx,
      now: now,
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
      receiverAccountId: ownerId,
      type: 'panen_hilang',
      title: 'Kabar panen • $plotName',
      body: 'Ada panen yang dilaporkan hilang di $plotName.',
      route: '/owner/plots/$plotId',
    );
  }

  Future<void> _insertNotification(
    SqliteWriteContext tx, {
    required String now,
    required String actorAccountId,
    required String deviceCode,
    required String receiverAccountId,
    required String type,
    required String title,
    required String body,
    required String route,
  }) => tx.execute(
    '''
    INSERT INTO pemberitahuan (
      id, dibuat_pada, dibuat_oleh, kode_hp,
      akun_id, jenis, judul, isi, rute, dibaca_pada
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
    ''',
    [
      _idGenerator.nextId(),
      now,
      actorAccountId,
      deviceCode,
      receiverAccountId,
      type,
      title,
      body,
      route,
    ],
  );

  /// Updates an existing harvest's state (e.g. `di_kebun` -> `ditahan` or `hilang`).
  Future<void> updateHarvestState({
    required String harvestId,
    required HarvestState newState,
    String? photoPath,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final existing = await _db.getOptional(
      'SELECT * FROM panen WHERE id = ?',
      [harvestId],
    );
    if (existing == null) {
      throw StateError('Harvest $harvestId not found');
    }
    // A photo taken at harvest time is evidence, so it is never replaced.
    final existingPhoto = existing['foto_path'] as String?;
    final addedPhoto =
        existingPhoto == null && photoPath != null && photoPath.trim().isNotEmpty
        ? photoPath.trim()
        : null;
    final effectivePhoto = existingPhoto ?? addedPhoto;
    final effectiveNote = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : existing['catatan'] as String?;
    if (newState == HarvestState.hilang &&
        (effectivePhoto == null || effectivePhoto.isEmpty) &&
        (effectiveNote == null || effectiveNote.isEmpty)) {
      throw ArgumentError('Lost harvest requires photo or note');
    }

    final now = _clock.nowIsoUtc();
    final plotId = existing['lahan_id'] as String;
    final tenancyId = existing['garapan_id'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE panen SET keadaan = ?, foto_path = ?, catatan = ? WHERE id = ?',
        [newState.dbValue, effectivePhoto, effectiveNote, harvestId],
      );
      if (addedPhoto != null) {
        await queueRecordPhoto(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          table: 'panen',
          rowId: harvestId,
          localPath: addedPhoto,
        );
      }
      if (newState == HarvestState.hilang) {
        await tx.execute(
          '''
          INSERT INTO pemeriksaan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, garapan_id, nota_lahan_id, kabar_panen_id,
            jenis, pesan, dijelaskan_pada, penjelasan,
            penjelasan_ditolak_pada, alasan_ditolak
          ) VALUES (?, ?, ?, ?, ?, ?, NULL, NULL, 'panen_hilang', ?, ?, ?, NULL, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            plotId,
            tenancyId,
            effectiveNote ?? 'Panen dilaporkan hilang',
            now,
            effectiveNote,
          ],
        );
        await _notifyOwnerHarvestLost(
          tx,
          plotId: plotId,
          now: now,
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
        );
      }
    });
  }

  /// Records an external sale across 1 or more plots (and optional unregistered
  /// "kebun lain" remainder) atomically in ONE transaction (`UC-17-T3..T5, T8, T9`).
  ///
  /// Writes `nota_luar`, `nota_lahan`, `panen_nota`, `buku_kas(bagian_pemilik)`,
  /// `pemeriksaan`, and `antrean_foto` together.
  Future<RecordedExternalSaleResult> recordExternalSale({
    required String collectorName,
    String? collectorWhatsapp,
    required String dateYmd,
    required int receiptTotalNettoGram,
    int? brutoGram,
    int? deductionGram,
    required int? pricePerKg,
    int adjustmentRupiah = 0,
    String? adjustmentNote,
    int? totalOnReceiptRupiah,
    String? photoPath,
    ReceiptPhotoSource? photoSource,
    String? photoSha256,
    QualityPenaltyReason? qualityReason,
    bool isBrondolan = false,
    bool recordedByOwner = false,
    bool hasUnregisteredOtherPlot = false,
    required List<ExternalSalePlotSlice> plotSlices,
    List<HarvestSaleLinkInput> harvestLinks = const [],
    required String actorAccountId,
    required String deviceCode,
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    final cleanCollector = collectorName.trim();
    if (cleanCollector.isEmpty) {
      throw ArgumentError('Collector name is required');
    }
    if (plotSlices.isEmpty) {
      throw ArgumentError('At least one plot slice is required');
    }

    final calc = calculateExternalSale(
      receiptTotalNettoGram: receiptTotalNettoGram,
      pricePerKg: pricePerKg,
      adjustmentRupiah: adjustmentRupiah,
      totalOnReceiptRupiah: totalOnReceiptRupiah,
    );

    final allocations = allocateReceiptToPlots(
      totalNettoGram: receiptTotalNettoGram,
      totalValueRupiah: calc.effectiveReceiptValueRupiah,
      allowUnregisteredPlotRemainder: hasUnregisteredOtherPlot,
      allocations: plotSlices
          .map(
            (s) => PlotAllocationInput(
              plotId: s.plotId,
              tenancyId: s.tenancyId,
              plotName: s.plotName,
              commodity: s.commodity,
              ownerShareBp: s.ownerShareBp,
              nettoGram: s.nettoGram,
            ),
          )
          .toList(growable: false),
    );

    final now = _clock.nowIsoUtc();
    final isGrouped = plotSlices.length > 1 || hasUnregisteredOtherPlot;
    final receiptGroupId = isGrouped ? _idGenerator.nextId() : null;
    final cleanPhoto =
        (photoPath == null || photoPath.trim().isEmpty) ? null : photoPath.trim();
    final finalAdjNote = _buildAdjustmentNote(
      adjustmentNote: adjustmentNote,
      isBrondolan: isBrondolan,
    );

    final extIds = <String>[];
    final plotReceiptIds = <String>[];

    await _db.writeTransaction((tx) async {
      final plotReceiptIdByPlotId = <String, String>{};

      if (recordedByOwner) {
        for (final slice in plotSlices) {
          final worker = await tx.getOptional(
            'SELECT penggarap_akun_id FROM garapan WHERE id = ?',
            [slice.tenancyId],
          );
          final workerId = worker?['penggarap_akun_id'] as String?;
          if (workerId == null || workerId == actorAccountId) continue;
          await _insertNotification(
            tx,
            now: now,
            actorAccountId: actorAccountId,
            deviceCode: deviceCode,
            receiverAccountId: workerId,
            type: 'nota_masuk',
            title: 'Penjualan dicatat pemilik • ${slice.plotName}',
            body: 'Buka Riwayat untuk memeriksa dan menyetujuinya.',
            route: '/worker',
          );
        }
      }

      for (var i = 0; i < plotSlices.length; i++) {
        final slice = plotSlices[i];
        final alloc = allocations[i];
        final extId = _idGenerator.nextId();
        final nlId = _idGenerator.nextId();
        extIds.add(extId);
        plotReceiptIds.add(nlId);
        plotReceiptIdByPlotId[slice.plotId] = nlId;

        await tx.execute(
          '''
          INSERT INTO nota_luar (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, garapan_id, nama_pengepul, nomor_wa_pengepul,
            tanggal, bruto_gram, potongan_gram, netto_gram,
            harga_per_kg, penyesuaian, keterangan_penyesuaian, total_di_nota,
            foto_path, disetujui_penggarap_pada, alasan_mutu,
            kelompok_nota_id, netto_nota_gram, foto_asal, foto_sha256
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            extId,
            now,
            actorAccountId,
            deviceCode,
            slice.plotId,
            slice.tenancyId,
            cleanCollector,
            collectorWhatsapp?.trim().isEmpty ?? true
                ? null
                : collectorWhatsapp!.trim(),
            dateYmd,
            plotSlices.length == 1 ? brutoGram : null,
            plotSlices.length == 1 ? deductionGram : null,
            slice.nettoGram,
            pricePerKg,
            plotSlices.length == 1 ? adjustmentRupiah : 0,
            finalAdjNote,
            totalOnReceiptRupiah,
            cleanPhoto,
            recordedByOwner ? null : now,
            qualityReason?.dbValue,
            receiptGroupId,
            receiptTotalNettoGram,
            cleanPhoto != null ? (photoSource ?? ReceiptPhotoSource.camera).dbValue : null,
            cleanPhoto != null ? photoSha256 : null,
          ],
        );

        await tx.execute(
          '''
          INSERT INTO nota_lahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, garapan_id, nota_id, nota_luar_id,
            tanggal, nama_pengepul, bruto_gram, potongan_gram, netto_gram,
            kg_perkiraan, harga_per_kg, penyesuaian, keterangan_penyesuaian,
            nilai, bagian_pemilik, bagian_penggarap,
            label_sumber, pihak_sama, dihubungkan_susulan,
            ganda_dari_id, uang_diterima_pada, alasan_mutu, foto_path,
            ditolak_penggarap_pada, dibatalkan_pada
          ) VALUES (?, ?, ?, ?, ?, ?, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'dicatat_sendiri', 0, 0, NULL, NULL, ?, ?, NULL, NULL)
          ''',
          [
            nlId,
            now,
            actorAccountId,
            deviceCode,
            slice.plotId,
            slice.tenancyId,
            extId,
            dateYmd,
            cleanCollector,
            plotSlices.length == 1 ? brutoGram : null,
            plotSlices.length == 1 ? deductionGram : null,
            slice.nettoGram,
            slice.isEstimatedKg ? 1 : 0,
            pricePerKg,
            plotSlices.length == 1 ? adjustmentRupiah : 0,
            finalAdjNote,
            alloc.valueRupiah,
            alloc.ownerShareRupiah,
            alloc.workerShareRupiah,
            qualityReason?.dbValue,
            cleanPhoto,
          ],
        );

        if (alloc.ownerShareRupiah != null && alloc.ownerShareRupiah! > 0) {
          await _cashLedger.writeEntry(
            tx,
            id: _idGenerator.nextId(),
            createdAt: now,
            createdBy: actorAccountId,
            deviceCode: deviceCode,
            book: LedgerBook.workerOwner,
            type: LedgerEntryType.ownerShare,
            amount: alloc.ownerShareRupiah!,
            source: LedgerSource.nonCash,
            plotId: slice.plotId,
            tenancyId: slice.tenancyId,
            plotReceiptId: nlId,
          );
        }

        if (calc.isCalculationMismatch) {
          await tx.execute(
            '''
            INSERT INTO pemeriksaan (
              id, dibuat_pada, dibuat_oleh, kode_hp,
              lahan_id, garapan_id, nota_lahan_id, kabar_panen_id,
              jenis, pesan, dijelaskan_pada, penjelasan,
              penjelasan_ditolak_pada, alasan_ditolak
            ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, 'hitungan_tidak_cocok', ?, NULL, NULL, NULL, NULL)
            ''',
            [
              _idGenerator.nextId(),
              now,
              actorAccountId,
              deviceCode,
              slice.plotId,
              slice.tenancyId,
              nlId,
              'Hitungan nota berbeda dengan total di nota',
            ],
          );
        }

        if (cleanPhoto == null) {
          await tx.execute(
            '''
            INSERT INTO pemeriksaan (
              id, dibuat_pada, dibuat_oleh, kode_hp,
              lahan_id, garapan_id, nota_lahan_id, kabar_panen_id,
              jenis, pesan, dijelaskan_pada, penjelasan,
              penjelasan_ditolak_pada, alasan_ditolak
            ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, 'tanpa_foto_nota', ?, NULL, NULL, NULL, NULL)
            ''',
            [
              _idGenerator.nextId(),
              now,
              actorAccountId,
              deviceCode,
              slice.plotId,
              slice.tenancyId,
              nlId,
              'Penjualan dikirim tanpa foto nota',
            ],
          );
        }

        if (cleanPhoto != null) {
          final photoQueueId = _idGenerator.nextId();
          await tx.execute(
            '''
            INSERT INTO antrean_foto (
              id, dibuat_pada, dibuat_oleh, kode_hp,
              tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
            ) VALUES (?, ?, ?, ?, 'nota_luar', ?, ?, ?, 0, NULL)
            ''',
            [
              photoQueueId,
              now,
              actorAccountId,
              deviceCode,
              extId,
              cleanPhoto,
              'nota_luar/$photoQueueId.jpg',
            ],
          );
        }
      }

      // Link harvests M:N (`panen_nota`) and mark fully sold harvests as `terjual`.
      final touchedHarvestIds = <String>{};
      for (final link in harvestLinks) {
        if (link.gram <= 0) continue;
        final nlId = plotReceiptIdByPlotId[link.plotId];
        if (nlId == null) continue;
        await tx.execute(
          '''
          INSERT INTO panen_nota (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, panen_id, nota_lahan_id, gram
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            link.plotId,
            link.harvestId,
            nlId,
            link.gram,
          ],
        );
        touchedHarvestIds.add(link.harvestId);
      }

      for (final hId in touchedHarvestIds) {
        final hRow = await tx.getOptional(
          'SELECT berat_kebun_gram FROM panen WHERE id = ?',
          [hId],
        );
        final fieldGram = hRow?['berat_kebun_gram'] as int?;
        final sumRow = await tx.get(
          'SELECT COALESCE(SUM(gram), 0) AS total FROM panen_nota WHERE panen_id = ?',
          [hId],
        );
        final totalSold = (sumRow['total'] as int?) ?? 0;
        if (fieldGram == null || totalSold >= fieldGram) {
          await tx.execute(
            "UPDATE panen SET keadaan = 'terjual' WHERE id = ?",
            [hId],
          );
        }
      }

      if (onBeforeCommitForTest != null) {
        await onBeforeCommitForTest();
      }
    });

    return RecordedExternalSaleResult(
      calculation: calc,
      receiptGroupId: receiptGroupId,
      externalReceiptIds: extIds,
      plotReceiptIds: plotReceiptIds,
      allocations: allocations,
      hasUnregisteredOtherPlot: hasUnregisteredOtherPlot,
    );
  }

  /// Cancels a `nota_lahan` created under the wrong plot, writing a `buku_kas`
  /// reversal (`pembalik`) and `pemeriksaan` entry in one transaction (`UC-17`).
  Future<void> cancelWrongPlotSale({
    required String plotReceiptId,
    required String reason,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Cancellation reason is required');
    }
    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      final nl = await tx.getOptional(
        'SELECT lahan_id, garapan_id, dibatalkan_pada FROM nota_lahan WHERE id = ?',
        [plotReceiptId],
      );
      if (nl == null) throw StateError('Plot receipt $plotReceiptId not found');
      if (nl['dibatalkan_pada'] != null) return;

      await tx.execute(
        'UPDATE nota_lahan SET dibatalkan_pada = ? WHERE id = ?',
        [now, plotReceiptId],
      );

      final shareRow = await tx.getOptional(
        '''
        SELECT id FROM buku_kas
        WHERE nota_lahan_id = ?
          AND jenis = 'bagian_pemilik'
          AND buku = 'penggarap_pemilik'
        LIMIT 1
        ''',
        [plotReceiptId],
      );
      if (shareRow != null) {
        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: shareRow['id'] as String,
          note: cleanReason,
        );
      }

      await tx.execute(
        '''
        INSERT INTO pemeriksaan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, nota_lahan_id, kabar_panen_id,
          jenis, pesan, dijelaskan_pada, penjelasan,
          penjelasan_ditolak_pada, alasan_ditolak
        ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, 'salah_pilih_kebun', ?, ?, ?, NULL, NULL)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          nl['lahan_id'] as String,
          nl['garapan_id'] as String,
          plotReceiptId,
          'Catatan dibatalkan karena salah pilih kebun',
          now,
          cleanReason,
        ],
      );
    });
  }

  /// Returns the most recent deduction (`potongan_gram`) from the same
  /// collector name to offer as default (`UC-17`).
  Future<int?> getLastDeductionForCollector({
    required String plotId,
    required String collectorName,
  }) async {
    final clean = collectorName.trim().toLowerCase();
    if (clean.isEmpty) return null;
    final row = await _db.getOptional(
      '''
      SELECT potongan_gram
      FROM nota_luar
      WHERE lahan_id = ?
        AND LOWER(TRIM(nama_pengepul)) = ?
        AND potongan_gram IS NOT NULL
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [plotId, clean],
    );
    return row?['potongan_gram'] as int?;
  }

  /// Checks if a collector already created a `dari_pengepul` `nota_lahan` on
  /// the same plot and date so the UI can ask "Ini penjualan yang sama?" (`UC-17`).
  Future<({String plotReceiptId, String collectorName, int nettoGram})?>
  findExistingCollectorSaleOnDate({
    required String plotId,
    required String dateYmd,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT id, nama_pengepul, netto_gram
      FROM nota_lahan
      WHERE lahan_id = ?
        AND tanggal = ?
        AND label_sumber = 'dari_pengepul'
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [plotId, dateYmd],
    );
    if (row == null) return null;
    return (
      plotReceiptId: row['id'] as String,
      collectorName: row['nama_pengepul'] as String,
      nettoGram: row['netto_gram'] as int,
    );
  }

  /// Lists harvests with their remaining unsold kg (`UC-17-T4`, K3).
  Future<List<HarvestRemainingSummary>> listHarvestsWithRemaining({
    required List<String> tenancyIds,
    String? plotIdFilter,
  }) async {
    if (tenancyIds.isEmpty) return const [];
    final placeholders = List.filled(tenancyIds.length, '?').join(', ');
    final args = <Object?>[...tenancyIds];
    final plotClause = plotIdFilter != null ? ' AND p.lahan_id = ?' : '';
    if (plotIdFilter != null) args.add(plotIdFilter);

    final harvestRows = await _db.getAll(
      '''
      SELECT p.*,
             EXISTS(
               SELECT 1 FROM antrean_foto af
               WHERE af.tabel = 'panen' AND af.baris_id = p.id AND af.terkirim_pada IS NULL
             ) AS foto_belum_terkirim
      FROM panen p
      WHERE p.garapan_id IN ($placeholders)$plotClause
      ORDER BY p.waktu DESC, p.dibuat_pada DESC
      ''',
      args,
    );
    if (harvestRows.isEmpty) return const [];

    final harvests = harvestRows.map(_mapHarvest).toList(growable: false);
    final hIds = harvests.map((h) => h.id).toList();
    final hPh = List.filled(hIds.length, '?').join(', ');
    final linkRows = await _db.getAll(
      '''
      SELECT pn.panen_id, pn.gram
      FROM panen_nota pn
      JOIN nota_lahan nl ON nl.id = pn.nota_lahan_id
      WHERE pn.panen_id IN ($hPh)
        AND nl.dibatalkan_pada IS NULL
        AND nl.ditolak_penggarap_pada IS NULL
      ''',
      hIds,
    );

    final links = linkRows
        .map(
          (r) => (
            harvestId: r['panen_id'] as String,
            gram: r['gram'] as int,
          ),
        )
        .toList(growable: false);
    return computeHarvestRemainingSummaries(harvests: harvests, links: links);
  }

  /// Loads worker history (harvests + sales) optionally filtered by [plotIdFilter]
  /// (`UC-17-T6`).
  Future<WorkerHistoryData> loadWorkerHistory({
    required List<String> tenancyIds,
    String? plotIdFilter,
  }) async {
    if (tenancyIds.isEmpty) {
      return const WorkerHistoryData(harvests: [], sales: []);
    }
    final harvests = await listHarvestsWithRemaining(
      tenancyIds: tenancyIds,
      plotIdFilter: plotIdFilter,
    );

    final placeholders = List.filled(tenancyIds.length, '?').join(', ');
    final args = <Object?>[...tenancyIds];
    final plotClause = plotIdFilter != null ? ' AND nl.lahan_id = ?' : '';
    if (plotIdFilter != null) args.add(plotIdFilter);

    final saleRows = await _db.getAll(
      '''
      SELECT nl.*,
             COALESCE(l.nama, '') AS lahan_nama,
             nlu.foto_asal,
             nlu.kelompok_nota_id,
             nlu.netto_nota_gram,
             (nlu.id IS NOT NULL
               AND nlu.disetujui_penggarap_pada IS NULL
               AND nlu.dibuat_oleh = l.pemilik_akun_id
             ) AS dicatat_pemilik,
             EXISTS(
               SELECT 1 FROM pemeriksaan pm
               WHERE pm.nota_lahan_id = nl.id AND pm.jenis = 'hitungan_tidak_cocok'
             ) AS ada_beda_hitung,
             EXISTS(
               SELECT 1 FROM antrean_foto af
               WHERE af.tabel = 'nota_luar' AND af.baris_id = nl.nota_luar_id AND af.terkirim_pada IS NULL
             ) AS foto_belum_terkirim
      FROM nota_lahan nl
      LEFT JOIN lahan l ON l.id = nl.lahan_id
      LEFT JOIN nota_luar nlu ON nlu.id = nl.nota_luar_id
      WHERE nl.garapan_id IN ($placeholders)$plotClause
      ORDER BY nl.tanggal DESC, nl.dibuat_pada DESC
      ''',
      args,
    );

    final sales = saleRows
        .map(
          (r) => WorkerSaleHistoryItem(
            plotReceiptId: r['id'] as String,
            plotId: r['lahan_id'] as String,
            plotName: (r['lahan_nama'] as String?) ?? '',
            tenancyId: r['garapan_id'] as String,
            dateYmd: r['tanggal'] as String,
            collectorName: r['nama_pengepul'] as String,
            nettoGram: r['netto_gram'] as int,
            pricePerKg: r['harga_per_kg'] as int?,
            adjustmentRupiah: (r['penyesuaian'] as int?) ?? 0,
            adjustmentNote: r['keterangan_penyesuaian'] as String?,
            valueRupiah: r['nilai'] as int?,
            ownerShareRupiah: r['bagian_pemilik'] as int?,
            workerShareRupiah: r['bagian_penggarap'] as int?,
            sourceLabel: r['label_sumber'] as String,
            isEstimatedKg: ((r['kg_perkiraan'] as int?) ?? 0) == 1,
            isCalculationMismatch: ((r['ada_beda_hitung'] as int?) ?? 0) == 1,
            isUnsynced: ((r['foto_belum_terkirim'] as int?) ?? 0) == 1,
            isCancelled: r['dibatalkan_pada'] != null,
            isRejectedByWorker: r['ditolak_penggarap_pada'] != null,
            qualityReason: QualityPenaltyReason.fromDbValue(
              r['alasan_mutu'] as String?,
            ),
            photoSource: ReceiptPhotoSource.fromDbValue(
              r['foto_asal'] as String?,
            ),
            hasOtherPlotInReceipt: r['kelompok_nota_id'] != null,
            photoPath: r['foto_path'] as String?,
            externalReceiptId: r['nota_luar_id'] as String?,
            needsWorkerApproval: r['dicatat_pemilik'] == 1,
          ),
        )
        .toList(growable: false);

    return WorkerHistoryData(harvests: harvests, sales: sales);
  }

  /// Lists upcoming `jadwal_kebun` items for the worker's active plots (`UC-17-T1`).
  Future<List<WorkerUpcomingTask>> listUpcomingTasks(
    List<String> plotIds,
  ) async {
    if (plotIds.isEmpty) return const [];
    final placeholders = List.filled(plotIds.length, '?').join(', ');
    final rows = await _db.getAll(
      '''
      SELECT j.id, j.lahan_id, COALESCE(l.nama, '') AS lahan_nama,
             j.pekerjaan, j.tanggal_berikutnya
      FROM jadwal_kebun j
      LEFT JOIN lahan l ON l.id = j.lahan_id
      WHERE j.lahan_id IN ($placeholders)
        AND j.aktif = 1
        AND j.tanggal_berikutnya IS NOT NULL
      ORDER BY j.tanggal_berikutnya ASC
      LIMIT 5
      ''',
      plotIds,
    );
    return rows
        .map(
          (r) => WorkerUpcomingTask(
            id: r['id'] as String,
            plotId: r['lahan_id'] as String,
            plotName: (r['lahan_nama'] as String?) ?? '',
            taskName: r['pekerjaan'] as String,
            nextDateYmd: r['tanggal_berikutnya'] as String,
          ),
        )
        .toList(growable: false);
  }

  /// Queries a worker's share summary (total worker share Rupiah and pending
  /// owner share Rupiah to remit) across all their active tenancies (`UC-17-T1`).
  Future<({int totalWorkerShareRupiah, int pendingOwnerShareRupiah})>
  getWorkerShareSummary(List<String> tenancyIds) async {
    if (tenancyIds.isEmpty) {
      return (totalWorkerShareRupiah: 0, pendingOwnerShareRupiah: 0);
    }
    final ph = List.filled(tenancyIds.length, '?').join(', ');
    final row = await _db.get(
      '''
      SELECT COALESCE(SUM(COALESCE(bagian_penggarap, 0)), 0) AS total_penggarap
      FROM nota_lahan
      WHERE garapan_id IN ($ph)
        AND dibatalkan_pada IS NULL
        AND ditolak_penggarap_pada IS NULL
        AND ganda_dari_id IS NULL
      ''',
      tenancyIds,
    );
    final balRow = await _db.get(
      '''
      SELECT COALESCE(SUM(efek_bagian), 0) AS sisa_bagian
      FROM buku_kas
      WHERE buku = 'penggarap_pemilik'
        AND garapan_id IN ($ph)
      ''',
      tenancyIds,
    );
    return (
      totalWorkerShareRupiah: (row['total_penggarap'] as int?) ?? 0,
      pendingOwnerShareRupiah: (balRow['sisa_bagian'] as int?) ?? 0,
    );
  }

  /// Worker approves an external receipt that was recorded by the owner (`UC-17`).
  Future<void> approveOwnerRecordedSale(String externalReceiptId) async {
    await _db.execute(
      'UPDATE nota_luar SET disetujui_penggarap_pada = ? WHERE id = ?',
      [_clock.nowIsoUtc(), externalReceiptId],
    );
  }

  HarvestRecord _mapHarvest(Map<String, dynamic> r) {
    return HarvestRecord(
      id: r['id'] as String,
      plotId: r['lahan_id'] as String,
      tenancyId: r['garapan_id'] as String,
      timeIso: r['waktu'] as String,
      photoPath: r['foto_path'] as String?,
      fieldWeightGram: r['berat_kebun_gram'] as int?,
      scalePhotoPath: r['foto_timbangan_path'] as String?,
      unitCount: r['jumlah_satuan'] as int?,
      lat: (r['lat'] as num?)?.toDouble(),
      lng: (r['lng'] as num?)?.toDouble(),
      isMockLocation: ((r['lokasi_tiruan'] as int?) ?? 0) == 1,
      state: HarvestState.fromDbValue(r['keadaan'] as String),
      lateReason: r['alasan_belakangan'] as String?,
      note: r['catatan'] as String?,
      createdAt: r['dibuat_pada'] as String,
      isUnsynced: ((r['foto_belum_terkirim'] as int?) ?? 0) == 1,
    );
  }

  String? _combineBlurryNote(String? note, bool isPhotoBlurry) {
    final trimmed = note?.trim() ?? '';
    if (!isPhotoBlurry) return trimmed.isEmpty ? null : trimmed;
    if (trimmed.isEmpty) return 'Foto buram';
    return '$trimmed (Foto buram)';
  }

  String? _buildAdjustmentNote({
    String? adjustmentNote,
    required bool isBrondolan,
  }) {
    final clean = adjustmentNote?.trim() ?? '';
    if (!isBrondolan) return clean.isEmpty ? null : clean;
    if (clean.isEmpty) return 'brondolan';
    if (clean.toLowerCase().contains('brondolan')) return clean;
    return 'brondolan - $clean';
  }
}

final gardenRepositoryProvider = Provider<GardenRepository>((ref) {
  return GardenRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
