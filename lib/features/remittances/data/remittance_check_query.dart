import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// One remittance with the names and sales needed to check it (`UC-18`).
class RemittanceCheck {
  final RemittanceRecord remittance;
  final String plotName;
  final String workerName;
  final String ownerAccountId;
  final List<({String saleDateYmd, int amountRupiah})> sales;

  const RemittanceCheck({
    required this.remittance,
    required this.plotName,
    required this.workerName,
    required this.ownerAccountId,
    this.sales = const [],
  });
}

const _select = '''
  SELECT s.*, l.nama AS lahan_nama, l.pemilik_akun_id,
         COALESCE(g.nama_penggarap, '') AS nama_penggarap
  FROM setoran s
  JOIN lahan l ON l.id = s.lahan_id
  LEFT JOIN garapan g ON g.id = s.garapan_id
''';

RemittanceCheck _map(
  Map<String, Object?> row, [
  List<({String saleDateYmd, int amountRupiah})> sales = const [],
]) => RemittanceCheck(
  remittance: RemittanceRecord(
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
  ),
  plotName: row['lahan_nama'] as String,
  workerName: row['nama_penggarap'] as String,
  ownerAccountId: row['pemilik_akun_id'] as String,
  sales: sales,
);

/// Money the owner still has to check, oldest first so nothing is forgotten.
Future<List<RemittanceCheck>> listRemittancesToCheck(
  PowerSyncDatabase db,
  String ownerAccountId,
) async {
  final rows = await db.getAll(
    '''
    $_select
    WHERE l.pemilik_akun_id = ? AND s.status IN ('dikirim', 'berselisih')
    ORDER BY s.dibuat_pada ASC
    ''',
    [ownerAccountId],
  );
  return rows.map(_map).toList(growable: false);
}

Future<RemittanceCheck?> loadRemittanceCheck(
  PowerSyncDatabase db,
  String remittanceId,
) async {
  final row = await db.getOptional('$_select WHERE s.id = ?', [remittanceId]);
  if (row == null) return null;
  final sales = await db.getAll(
    '''
    SELECT nl.tanggal, sn.jumlah
    FROM setoran_nota sn
    JOIN nota_lahan nl ON nl.id = sn.nota_lahan_id
    WHERE sn.setoran_id = ?
    ORDER BY nl.tanggal ASC
    ''',
    [remittanceId],
  );
  return _map(row, [
    for (final sale in sales)
      (
        saleDateYmd: sale['tanggal'] as String,
        amountRupiah: sale['jumlah'] as int,
      ),
  ]);
}

/// Injectable so widget tests do not need a database.
typedef RemittancesToCheckLoader =
    Future<List<RemittanceCheck>> Function(String ownerAccountId);

final remittancesToCheckLoaderProvider = Provider<RemittancesToCheckLoader>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  return (ownerAccountId) => listRemittancesToCheck(db, ownerAccountId);
});
