import 'package:bukutimbang/core/db/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Owner share of one sale that the worker still has to send.
class OwedRemittance {
  final String plotReceiptId;
  final String tenancyId;
  final String plotId;
  final String plotName;

  /// Null while the owner's account has not been synced to this phone.
  final String? ownerName;
  final String saleDateYmd;
  final String? moneyReceivedOn;
  final int remitLimitDays;
  final int remainingRupiah;
  final int? workerShareRupiah;

  const OwedRemittance({
    required this.plotReceiptId,
    required this.tenancyId,
    required this.plotId,
    required this.plotName,
    this.ownerName,
    required this.saleDateYmd,
    this.moneyReceivedOn,
    required this.remitLimitDays,
    required this.remainingRupiah,
    this.workerShareRupiah,
  });
}

/// Lists owner shares the worker still has to send, oldest sale first.
///
/// Money already sent is not asked for again while the owner has yet to
/// confirm or while it is disputed. The total per tenancy never exceeds the
/// `buku_kas` balance (`SUM(efek_bagian)`), which stays the source of truth.
Future<List<OwedRemittance>> listOwedRemittances(
  PowerSyncDatabase db,
  List<String> tenancyIds,
) async {
  final result = <OwedRemittance>[];
  for (final tenancyId in tenancyIds) {
    final balance = await db.get(
      '''
      SELECT
        (SELECT COALESCE(SUM(efek_bagian), 0) FROM buku_kas
          WHERE buku = 'penggarap_pemilik' AND garapan_id = ?) -
        (SELECT COALESCE(SUM(jumlah - untuk_pinjaman), 0) FROM setoran
          WHERE garapan_id = ? AND status IN ('dikirim', 'berselisih')) AS sisa
      ''',
      [tenancyId, tenancyId],
    );
    var left = (balance['sisa'] as int?) ?? 0;
    if (left <= 0) continue;

    final rows = await db.getAll(
      '''
      SELECT nl.id, nl.lahan_id, nl.tanggal, nl.bagian_pemilik,
             nl.bagian_penggarap, nl.uang_diterima_pada,
             COALESCE(l.nama, '') AS lahan_nama,
             COALESCE(l.batas_hari_setor, 3) AS batas_hari_setor,
             a.nama AS pemilik_nama,
             (SELECT COALESCE(SUM(sn.jumlah), 0)
                FROM setoran_nota sn
                JOIN setoran s ON s.id = sn.setoran_id
               WHERE sn.nota_lahan_id = nl.id
                 AND s.status IN ('dikirim', 'diterima', 'berselisih')) AS terkirim
      FROM nota_lahan nl
      LEFT JOIN lahan l ON l.id = nl.lahan_id
      LEFT JOIN akun a ON a.id = l.pemilik_akun_id
      WHERE nl.garapan_id = ?
        AND nl.dibatalkan_pada IS NULL
        AND nl.ditolak_penggarap_pada IS NULL
        AND nl.ganda_dari_id IS NULL
        AND COALESCE(nl.bagian_pemilik, 0) > 0
      ORDER BY nl.tanggal DESC, nl.dibuat_pada DESC
      ''',
      [tenancyId],
    );

    // Newest first: extra money from earlier transfers settles older sales.
    for (final r in rows) {
      if (left <= 0) break;
      final unsent = (r['bagian_pemilik'] as int) - (r['terkirim'] as int);
      if (unsent <= 0) continue;
      final remaining = unsent < left ? unsent : left;
      left -= remaining;
      final owner = (r['pemilik_nama'] as String?)?.trim();
      result.add(
        OwedRemittance(
          plotReceiptId: r['id'] as String,
          tenancyId: tenancyId,
          plotId: r['lahan_id'] as String,
          plotName: r['lahan_nama'] as String,
          ownerName: owner == null || owner.isEmpty ? null : owner,
          saleDateYmd: r['tanggal'] as String,
          moneyReceivedOn: r['uang_diterima_pada'] as String?,
          remitLimitDays: r['batas_hari_setor'] as int,
          remainingRupiah: remaining,
          workerShareRupiah: r['bagian_penggarap'] as int?,
        ),
      );
    }
  }
  result.sort((a, b) => a.saleDateYmd.compareTo(b.saleDateYmd));
  return result;
}

/// Injectable so widget tests can supply owed amounts without a database.
typedef OwedRemittanceLoader =
    Future<List<OwedRemittance>> Function(List<String> tenancyIds);

final owedRemittanceLoaderProvider = Provider<OwedRemittanceLoader>((ref) {
  final db = ref.watch(databaseProvider);
  return (tenancyIds) => listOwedRemittances(db, tenancyIds);
});
