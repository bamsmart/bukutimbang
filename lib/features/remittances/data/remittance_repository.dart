import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/garden/domain/auto_checks.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Result returned when owner confirms a remittance (`UC-18-T3`, `T10`, K13).
class RemittanceConfirmationResult {
  final RemittanceRecord remittance;
  final int confirmedShareRupiah;
  final int confirmedLoanRupiah;
  final int overpaymentExcessRupiah;

  const RemittanceConfirmationResult({
    required this.remittance,
    required this.confirmedShareRupiah,
    required this.confirmedLoanRupiah,
    required this.overpaymentExcessRupiah,
  });
}

/// Repository for `setoran`, `setoran_nota`, `rekening_pemilik`,
/// `nota_lahan` payment/duplicate resolution, and owner-share `buku_kas`
/// entries (`UC-18-T3`, `T8`, `T9`, `T10`).
class RemittanceRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final CashLedger _cashLedger;

  const RemittanceRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
    CashLedger cashLedger = const CashLedger(),
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator,
       _cashLedger = cashLedger;

  /// Sends a single remittance for one plot (`UC-18-T3`).
  Future<RemittanceRecord> sendRemittance({
    required String plotId,
    required String tenancyId,
    required String actorAccountId,
    required String deviceCode,
    required int amountRupiah,
    int forLoanRupiah = 0,
    required RemittanceMethod method,
    String senderType = 'penggarap',
    String? proofPath,
    String? note,
    required List<RemittanceReceiptAllocation> receiptAllocations,
  }) async {
    if (amountRupiah <= 0 || forLoanRupiah < 0 || forLoanRupiah > amountRupiah) {
      throw ArgumentError('Invalid remittance amount');
    }

    final plotRow = await _db.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plotRow == null) {
      throw StateError('Plot not found: $plotId');
    }
    final ownerAccountId = plotRow['pemilik_akun_id'] as String;

    final list = await sendMultiPlotRemittance(
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
      totalTransferRupiah: amountRupiah,
      method: method,
      senderType: senderType,
      proofPath: proofPath,
      note: note,
      slices: [
        MultiPlotRemittanceSlice(
          plotId: plotId,
          tenancyId: tenancyId,
          ownerAccountId: ownerAccountId,
          amountRupiah: amountRupiah,
          forLoanRupiah: forLoanRupiah,
          receiptAllocations: receiptAllocations,
        ),
      ],
    );
    return list.first;
  }

  /// Sends one transfer split across multiple plots of the SAME owner (`UC-18-T3`).
  ///
  /// Throws [DifferentOwnersRemittanceException] if plots belong to different owners.
  /// Writes all `setoran`, `setoran_nota`, `antrean_foto`, and owner
  /// `pemberitahuan` rows atomically in a single transaction.
  Future<List<RemittanceRecord>> sendMultiPlotRemittance({
    required String actorAccountId,
    required String deviceCode,
    required int totalTransferRupiah,
    required RemittanceMethod method,
    String senderType = 'penggarap',
    String? proofPath,
    String? note,
    required List<MultiPlotRemittanceSlice> slices,
  }) async {
    validateMultiPlotRemittance(
      totalTransferRupiah: totalTransferRupiah,
      slices: slices,
    );

    // Double-check actual ownerAccountId from SQLite so spoofed slice metadata
    // cannot bypass the same-owner invariant, and enforce K5 (`forLoanRupiah <= remainingKasbon`).
    final resolvedOwnerIds = <String>{};
    for (final slice in slices) {
      final row = await _db.getOptional(
        'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
        [slice.plotId],
      );
      if (row == null) {
        throw StateError('Plot not found: ${slice.plotId}');
      }
      resolvedOwnerIds.add(row['pemilik_akun_id'] as String);

      if (slice.forLoanRupiah > 0) {
        final balRow = await _db.get(
          '''
          SELECT COALESCE(SUM(efek_pinjam), 0) AS saldo
          FROM buku_kas
          WHERE buku = 'penggarap_pemilik' AND garapan_id = ?
          ''',
          [slice.tenancyId],
        );
        final remainingKasbon = (balRow['saldo'] as int?) ?? 0;
        validateLoanInstallmentPayment(
          forLoanAmountRupiah: slice.forLoanRupiah,
          remainingKasbonRupiah: remainingKasbon,
        );
      }
    }
    if (resolvedOwnerIds.length > 1) {
      throw const DifferentOwnersRemittanceException();
    }

    final now = _clock.nowIsoUtc();
    final cleanProof =
        (proofPath == null || proofPath.trim().isEmpty) ? null : proofPath.trim();
    final cleanNote =
        (note == null || note.trim().isEmpty) ? null : note.trim();
    final created = <RemittanceRecord>[];

    await _db.writeTransaction((tx) async {
      for (final slice in slices) {
        final remittanceId = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO setoran (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            lahan_id, garapan_id, pengirim, jumlah,
            untuk_pinjaman, bukti_path, cara, status,
            dikonfirmasi_pada, catatan
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'dikirim', NULL, ?)
          ''',
          [
            remittanceId,
            now,
            actorAccountId,
            deviceCode,
            slice.plotId,
            slice.tenancyId,
            senderType,
            slice.amountRupiah,
            slice.forLoanRupiah,
            cleanProof,
            method.dbValue,
            cleanNote,
          ],
        );

        for (final alloc in slice.receiptAllocations) {
          if (alloc.amountRupiah <= 0) continue;
          await tx.execute(
            '''
            INSERT INTO setoran_nota (
              id, dibuat_pada, dibuat_oleh, kode_hp,
              lahan_id, setoran_id, nota_lahan_id, jumlah
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            ''',
            [
              _idGenerator.nextId(),
              now,
              actorAccountId,
              deviceCode,
              slice.plotId,
              remittanceId,
              alloc.plotReceiptId,
              alloc.amountRupiah,
            ],
          );
        }

        if (cleanProof != null) {
          final photoQueueId = _idGenerator.nextId();
          await tx.execute(
            '''
            INSERT INTO antrean_foto (
              id, dibuat_pada, dibuat_oleh, kode_hp,
              tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
            ) VALUES (?, ?, ?, ?, 'setoran', ?, ?, ?, 0, NULL)
            ''',
            [
              photoQueueId,
              now,
              actorAccountId,
              deviceCode,
              remittanceId,
              cleanProof,
              'setoran/$photoQueueId.jpg',
            ],
          );
        }

        created.add(
          RemittanceRecord(
            id: remittanceId,
            plotId: slice.plotId,
            tenancyId: slice.tenancyId,
            senderType: senderType,
            amountRupiah: slice.amountRupiah,
            forLoanRupiah: slice.forLoanRupiah,
            proofPath: cleanProof,
            method: method,
            status: RemittanceStatus.sent,
            confirmedAt: null,
            note: cleanNote,
            createdAt: now,
          ),
        );
      }

      // Notify owner without leaking Rupiah amounts on lock-screen body (UC-20 invariant)
      await tx.execute(
        '''
        INSERT INTO pemberitahuan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          akun_id, jenis, judul, isi, rute, dibaca_pada
        ) VALUES (?, ?, ?, ?, ?, 'setoran_dikirim', ?, ?, ?, NULL)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          resolvedOwnerIds.first,
          'Setoran bagi hasil dikirim',
          'Penggarap mencatat kiriman bagi hasil. Mohon periksa rekening Anda.',
          '/remittances/check/${created.first.id}',
        ],
      );
    });

    return created;
  }

  /// Owner-only confirmation of a sent remittance (`UC-18-T3`, `T10`, K2, K3, K13).
  ///
  /// Throws [OwnerOnlyActionException] if [actorAccountId] is NOT `lahan.pemilik_akun_id`.
  /// Writes `setoran.status = 'diterima'`, `buku_kas(setoran_diterima)` for
  /// `forShareRupiah`, and `buku_kas(bayar_pinjaman)` for `untuk_pinjaman`
  /// atomically in one transaction.
  Future<RemittanceConfirmationResult> confirmRemittanceReceived({
    required String remittanceId,
    required String actorAccountId,
    required String deviceCode,
    String? note,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT s.*, l.pemilik_akun_id
      FROM setoran s
      JOIN lahan l ON l.id = s.lahan_id
      WHERE s.id = ?
      ''',
      [remittanceId],
    );
    if (row == null) {
      throw StateError('Remittance not found: $remittanceId');
    }
    final ownerId = row['pemilik_akun_id'] as String;
    if (ownerId != actorAccountId) {
      throw const OwnerOnlyActionException('confirmRemittanceReceived');
    }

    final currentStatus = RemittanceStatus.fromDbValue(row['status'] as String);
    if (currentStatus == RemittanceStatus.received) {
      throw StateError('Remittance already confirmed');
    }
    if (currentStatus == RemittanceStatus.cancelled) {
      throw StateError('Cancelled remittance cannot be confirmed');
    }

    final plotId = row['lahan_id'] as String;
    final tenancyId = row['garapan_id'] as String;
    final amount = row['jumlah'] as int;
    final forLoan = (row['untuk_pinjaman'] as int?) ?? 0;
    final forShare = amount - forLoan;
    final method = RemittanceMethod.fromDbValue(row['cara'] as String);
    final ledgerSource = method == RemittanceMethod.cash
        ? LedgerSource.cash
        : LedgerSource.transfer;
    final now = _clock.nowIsoUtc();

    final allocations = await _db.getAll(
      'SELECT nota_lahan_id, jumlah FROM setoran_nota WHERE setoran_id = ?',
      [remittanceId],
    );

    var overpaymentExcess = 0;

    await _db.writeTransaction((tx) async {
      final fresh = await tx.getOptional(
        'SELECT status FROM setoran WHERE id = ?',
        [remittanceId],
      );
      if (fresh?['status'] != row['status']) {
        throw StateError('Setoran sudah diproses');
      }
      await tx.execute(
        '''
        UPDATE setoran
        SET status = 'diterima', dikonfirmasi_pada = ?, catatan = COALESCE(?, catatan)
        WHERE id = ?
        ''',
        [now, note, remittanceId],
      );

      if (forShare > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.remittanceReceived,
          amount: forShare,
          source: ledgerSource,
          plotId: plotId,
          tenancyId: tenancyId,
          plotReceiptId: allocations.length == 1
              ? allocations.first['nota_lahan_id'] as String
              : null,
          remittanceId: remittanceId,
          photoPath: row['bukti_path'] as String?,
          note: note ?? (row['catatan'] as String?),
        );
      }

      if (forLoan > 0) {
        await _cashLedger.writeEntry(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          book: LedgerBook.workerOwner,
          type: LedgerEntryType.payLoan,
          amount: forLoan,
          source: ledgerSource,
          plotId: plotId,
          tenancyId: tenancyId,
          remittanceId: remittanceId,
          photoPath: row['bukti_path'] as String?,
          note: note ?? (row['catatan'] as String?),
        );
      }

      // Calculate overpayment excess against allocated receipts (K13)
      if (allocations.isNotEmpty) {
        var totalExpectedShare = 0;
        var totalConfirmedAllocated = 0;
        for (final alloc in allocations) {
          final nlId = alloc['nota_lahan_id'] as String;
          final nl = await tx.getOptional(
            'SELECT bagian_pemilik FROM nota_lahan WHERE id = ?',
            [nlId],
          );
          totalExpectedShare += (nl?['bagian_pemilik'] as int?) ?? 0;

          final confirmedRow = await tx.get(
            '''
            SELECT COALESCE(SUM(sn.jumlah), 0) AS total
            FROM setoran_nota sn
            JOIN setoran s ON s.id = sn.setoran_id
            WHERE sn.nota_lahan_id = ? AND s.status = 'diterima'
            ''',
            [nlId],
          );
          totalConfirmedAllocated += (confirmedRow['total'] as int?) ?? 0;
        }
        if (totalConfirmedAllocated > totalExpectedShare) {
          overpaymentExcess = totalConfirmedAllocated - totalExpectedShare;
        }
      }
    });

    final updated = await getRemittanceById(remittanceId);
    return RemittanceConfirmationResult(
      remittance: updated!,
      confirmedShareRupiah: forShare,
      confirmedLoanRupiah: forLoan,
      overpaymentExcessRupiah: overpaymentExcess,
    );
  }

  /// Owner-only undo of accidental remittance confirmation (`UC-18-T10`, K12).
  ///
  /// Requires a non-empty [reason], writes `buku_kas(pembalik)` for every
  /// original ledger row tied to [remittanceId] (keeping both rows visible),
  /// resets `setoran.status = 'dikirim'`, clears `dikonfirmasi_pada`, and
  /// notifies the worker.
  Future<RemittanceRecord> undoRemittanceConfirmation({
    required String remittanceId,
    required String actorAccountId,
    required String deviceCode,
    required String reason,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      throw ArgumentError('Reason is required to undo confirmation');
    }

    final row = await _db.getOptional(
      '''
      SELECT s.*, l.pemilik_akun_id, g.penggarap_akun_id
      FROM setoran s
      JOIN lahan l ON l.id = s.lahan_id
      JOIN garapan g ON g.id = s.garapan_id
      WHERE s.id = ?
      ''',
      [remittanceId],
    );
    if (row == null) {
      throw StateError('Remittance not found: $remittanceId');
    }
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyActionException('undoRemittanceConfirmation');
    }
    if (row['status'] != RemittanceStatus.received.dbValue) {
      throw StateError('Only confirmed remittances can be undone');
    }

    final now = _clock.nowIsoUtc();
    final workerAccountId = row['penggarap_akun_id'] as String?;

    await _db.writeTransaction((tx) async {
      final ledgerRows = await tx.getAll(
        '''
        SELECT id FROM buku_kas
        WHERE setoran_id = ?
          AND jenis IN ('setoran_diterima', 'bayar_pinjaman')
          AND id NOT IN (
            SELECT membalik_id FROM buku_kas
            WHERE membalik_id IS NOT NULL AND setoran_id = ?
          )
        ''',
        [remittanceId, remittanceId],
      );

      for (final lr in ledgerRows) {
        await _cashLedger.writeReversal(
          tx,
          id: _idGenerator.nextId(),
          createdAt: now,
          createdBy: actorAccountId,
          deviceCode: deviceCode,
          reversesId: lr['id'] as String,
          note: cleanReason,
        );
      }

      await tx.execute(
        '''
        UPDATE setoran
        SET status = 'dikirim', dikonfirmasi_pada = NULL, catatan = ?
        WHERE id = ?
        ''',
        [cleanReason, remittanceId],
      );

      if (workerAccountId != null && workerAccountId.isNotEmpty) {
        await tx.execute(
          '''
          INSERT INTO pemberitahuan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            akun_id, jenis, judul, isi, rute, dibaca_pada
          ) VALUES (?, ?, ?, ?, ?, 'konfirmasi_setoran_dibatalkan', ?, ?, ?, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            workerAccountId,
            'Konfirmasi setoran dibatalkan',
            'Pemilik kebun membatalkan konfirmasi penerimaan setoran. Silakan cek rinciannya.',
            '/remittances/check/$remittanceId',
          ],
        );
      }
    });

    return (await getRemittanceById(remittanceId))!;
  }

  /// Owner marks remittance as disputed (`berselisih`) preserving both statements (`UC-18-T3`).
  Future<RemittanceRecord> disputeRemittance({
    required String remittanceId,
    required String actorAccountId,
    required String ownerStatement,
  }) async {
    final cleanStatement = ownerStatement.trim();
    if (cleanStatement.isEmpty) {
      throw ArgumentError('Owner statement is required');
    }
    final row = await _db.getOptional(
      '''
      SELECT s.catatan, l.pemilik_akun_id
      FROM setoran s
      JOIN lahan l ON l.id = s.lahan_id
      WHERE s.id = ?
      ''',
      [remittanceId],
    );
    if (row == null) throw StateError('Remittance not found: $remittanceId');
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyActionException('disputeRemittance');
    }

    final existingNote = (row['catatan'] as String?)?.trim();
    final combined = (existingNote == null || existingNote.isEmpty)
        ? 'Pemilik: $cleanStatement'
        : 'Penggarap: $existingNote | Pemilik: $cleanStatement';

    await _db.execute(
      '''
      UPDATE setoran
      SET status = 'berselisih', catatan = ?
      WHERE id = ?
      ''',
      [combined, remittanceId],
    );
    return (await getRemittanceById(remittanceId))!;
  }

  /// Worker cancels a sent remittance before owner confirms it (`UC-18`).
  Future<RemittanceRecord> cancelSentRemittanceByWorker({
    required String remittanceId,
    required String actorAccountId,
  }) async {
    final row = await _db.getOptional(
      'SELECT status, dibuat_oleh FROM setoran WHERE id = ?',
      [remittanceId],
    );
    if (row == null) throw StateError('Remittance not found: $remittanceId');
    if (row['status'] != RemittanceStatus.sent.dbValue) {
      throw StateError('Remittance can only be cancelled while status is dikirim');
    }

    await _db.execute(
      "UPDATE setoran SET status = 'dibatalkan' WHERE id = ?",
      [remittanceId],
    );
    return (await getRemittanceById(remittanceId))!;
  }

  /// Marks `nota_lahan.uang_diterima_pada` when collector pays worker later (`UC-18-T10`, K11).
  Future<void> setCollectorPaymentDate({
    required String plotReceiptId,
    required String? receivedAtIso,
  }) {
    return _db.execute(
      'UPDATE nota_lahan SET uang_diterima_pada = ? WHERE id = ?',
      [receivedAtIso, plotReceiptId],
    );
  }

  /// Owner-only append of bank account (`rekening_pemilik`, `UC-18-T9`).
  /// Notifies all active workers on the plot.
  Future<OwnerBankAccount> saveOwnerBankAccount({
    required String plotId,
    required String actorAccountId,
    required String deviceCode,
    required String bank,
    required String accountNumber,
    required String accountHolderName,
  }) async {
    final plot = await _db.getOptional(
      'SELECT pemilik_akun_id, nama FROM lahan WHERE id = ?',
      [plotId],
    );
    if (plot == null) throw StateError('Plot not found: $plotId');
    if (plot['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyActionException('saveOwnerBankAccount');
    }

    final cleanBank = bank.trim();
    final cleanNumber = accountNumber.trim();
    final cleanHolder = accountHolderName.trim();
    if (cleanBank.isEmpty || cleanNumber.isEmpty || cleanHolder.isEmpty) {
      throw ArgumentError('Bank, account number, and holder name are required');
    }

    final id = _idGenerator.nextId();
    final now = _clock.nowIsoUtc();
    final plotName = plot['nama'] as String;

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO rekening_pemilik (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, bank, nomor, atas_nama
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [id, now, actorAccountId, deviceCode, plotId, cleanBank, cleanNumber, cleanHolder],
      );

      final workers = await tx.getAll(
        '''
        SELECT DISTINCT penggarap_akun_id
        FROM garapan
        WHERE lahan_id = ? AND status = 'aktif' AND penggarap_akun_id IS NOT NULL
        ''',
        [plotId],
      );
      for (final w in workers) {
        final wId = w['penggarap_akun_id'] as String?;
        if (wId == null || wId.isEmpty) continue;
        await tx.execute(
          '''
          INSERT INTO pemberitahuan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            akun_id, jenis, judul, isi, rute, dibaca_pada
          ) VALUES (?, ?, ?, ?, ?, 'rekening_diganti', ?, ?, ?, NULL)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            wId,
            'Rekening pemilik diperbarui',
            'Rekening pemilik untuk $plotName baru diganti. Cek nomor terbaru di aplikasi sebelum transfer.',
            '/remittances/send',
          ],
        );
      }
    });

    return OwnerBankAccount(
      id: id,
      plotId: plotId,
      bank: cleanBank,
      accountNumber: cleanNumber,
      accountHolderName: cleanHolder,
      createdAt: now,
    );
  }

  /// Returns the latest `rekening_pemilik` row for [plotId], or null if unset.
  Future<OwnerBankAccount?> getLatestOwnerBankAccount(String plotId) async {
    final row = await _db.getOptional(
      '''
      SELECT * FROM rekening_pemilik
      WHERE lahan_id = ?
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [plotId],
    );
    if (row == null) return null;
    return OwnerBankAccount(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      bank: row['bank'] as String,
      accountNumber: row['nomor'] as String,
      accountHolderName: row['atas_nama'] as String,
      createdAt: row['dibuat_pada'] as String,
    );
  }

  /// Resolves same-plot duplicates (`UC-18-T8`, K10):
  /// When two active rows on the same plot share exact `tanggal` and `netto_gram`,
  /// keeps `dari_pengepul` first (or earliest `dibuat_pada`) and sets
  /// `ganda_dari_id` on the losing row so UC-19/UC-23 only count one.
  Future<({String winnerId, String duplicateId})> resolveSamePlotDuplicate({
    required String plotReceiptIdA,
    required String plotReceiptIdB,
  }) async {
    final rows = await _db.getAll(
      'SELECT * FROM nota_lahan WHERE id IN (?, ?)',
      [plotReceiptIdA, plotReceiptIdB],
    );
    if (rows.length != 2) {
      throw StateError('Both nota_lahan rows must exist');
    }

    HistoricalReceiptCheckItem toItem(Map<String, Object?> r) =>
        HistoricalReceiptCheckItem(
          plotReceiptId: r['id'] as String,
          plotId: r['lahan_id'] as String,
          dateYmd: r['tanggal'] as String,
          collectorName: (r['nama_pengepul'] as String?) ?? '',
          receiptTotalNettoGram: r['netto_gram'] as int,
          pricePerKg: r['harga_per_kg'] as int?,
          sourceLabel: r['label_sumber'] as String,
          createdAt: r['dibuat_pada'] as String,
        );

    final a = toItem(rows[0]);
    final b = toItem(rows[1]);
    if (a.plotId != b.plotId) {
      throw ArgumentError('Use cross-plot flagging for different plots');
    }
    final resolved = resolveSamePlotDuplicateWinner(a, b);
    await _db.execute(
      'UPDATE nota_lahan SET ganda_dari_id = ? WHERE id = ?',
      [resolved.winnerId, resolved.duplicateId],
    );
    return resolved;
  }

  /// Owner overrides a same-plot duplicate mark, declaring both sales distinct (`UC-18-T8`).
  Future<void> markDifferentSalesOverride({
    required String duplicatePlotReceiptId,
    required String actorAccountId,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT l.pemilik_akun_id
      FROM nota_lahan nl
      JOIN lahan l ON l.id = nl.lahan_id
      WHERE nl.id = ?
      ''',
      [duplicatePlotReceiptId],
    );
    if (row == null) throw StateError('Plot receipt not found');
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw const OwnerOnlyActionException('markDifferentSalesOverride');
    }
    await _db.execute(
      'UPDATE nota_lahan SET ganda_dari_id = NULL WHERE id = ?',
      [duplicatePlotReceiptId],
    );
  }

  /// Sum of confirmed (`status = 'diterima'`) remittance allocations for one
  /// `nota_lahan` row (used by R13, K2, K3, K13).
  Future<int> getConfirmedRemittedForPlotReceipt(String plotReceiptId) async {
    final row = await _db.get(
      '''
      SELECT COALESCE(SUM(sn.jumlah), 0) AS total
      FROM setoran_nota sn
      JOIN setoran s ON s.id = sn.setoran_id
      WHERE sn.nota_lahan_id = ? AND s.status = 'diterima'
      ''',
      [plotReceiptId],
    );
    return (row['total'] as int?) ?? 0;
  }

  /// Computes owner-share balance strictly from `buku_kas` (`SUM(efek_bagian)`) (`UC-18-T10`, K12).
  Future<int> getOwnerShareBalanceForTenancy(String tenancyId) async {
    final row = await _db.get(
      '''
      SELECT COALESCE(SUM(efek_bagian), 0) AS balance
      FROM buku_kas
      WHERE buku = 'penggarap_pemilik' AND garapan_id = ?
      ''',
      [tenancyId],
    );
    return (row['balance'] as int?) ?? 0;
  }

  /// Computes loan balance strictly from `buku_kas` (`SUM(efek_pinjam)`).
  Future<int> getWorkerLoanBalanceForTenancy(String tenancyId) async {
    final row = await _db.get(
      '''
      SELECT COALESCE(SUM(efek_pinjam), 0) AS balance
      FROM buku_kas
      WHERE buku = 'penggarap_pemilik' AND garapan_id = ?
      ''',
      [tenancyId],
    );
    return (row['balance'] as int?) ?? 0;
  }

  /// Fetches a remittance by ID.
  Future<RemittanceRecord?> getRemittanceById(String remittanceId) async {
    final row = await _db.getOptional(
      'SELECT * FROM setoran WHERE id = ?',
      [remittanceId],
    );
    if (row == null) return null;
    return _mapRemittance(row);
  }

  /// Lists all remittances for a tenancy, newest first.
  Future<List<RemittanceRecord>> listRemittancesForTenancy(
    String tenancyId,
  ) async {
    final rows = await _db.getAll(
      'SELECT * FROM setoran WHERE garapan_id = ? ORDER BY dibuat_pada DESC',
      [tenancyId],
    );
    return rows.map(_mapRemittance).toList(growable: false);
  }

  RemittanceRecord _mapRemittance(Map<String, Object?> row) {
    return RemittanceRecord(
      id: row['id'] as String,
      plotId: row['lahan_id'] as String,
      tenancyId: row['garapan_id'] as String,
      senderType: row['pengirim'] as String,
      amountRupiah: row['jumlah'] as int,
      forLoanRupiah: (row['untuk_pinjaman'] as int?) ?? 0,
      proofPath: row['bukti_path'] as String?,
      method: RemittanceMethod.fromDbValue(row['cara'] as String),
      status: RemittanceStatus.fromDbValue(row['status'] as String),
      confirmedAt: row['dikonfirmasi_pada'] as String?,
      note: row['catatan'] as String?,
      createdAt: row['dibuat_pada'] as String,
    );
  }
}

final remittanceRepositoryProvider = Provider<RemittanceRepository>((ref) {
  return RemittanceRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
