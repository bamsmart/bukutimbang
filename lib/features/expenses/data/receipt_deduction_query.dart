import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// `UC-22` `K9`: whether a receipt within three days of [dateYmd] already
/// carries a negative adjustment, so a harvest or transport cost may have been
/// deducted there.
Future<bool> hasPossibleReceiptDeductionIn(
  SqliteReadContext db, {
  required String plotId,
  required String category,
  required String dateYmd,
}) async {
  if (!isHarvestOrTransportCost(category)) return false;
  final row = await db.getOptional(
    '''
    SELECT id FROM nota_lahan
    WHERE lahan_id = ? AND penyesuaian < 0
      AND tanggal >= ? AND tanggal <= ?
      AND dibatalkan_pada IS NULL
      AND ditolak_penggarap_pada IS NULL
      AND ganda_dari_id IS NULL
    LIMIT 1
    ''',
    [
      plotId,
      addDaysYmd(dateYmd, -kDeductedFeeWindowDays),
      addDaysYmd(dateYmd, kDeductedFeeWindowDays),
    ],
  );
  return row != null;
}
