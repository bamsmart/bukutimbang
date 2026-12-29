import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Repository for `aturan_potongan` and deduction settings on `bisnis`.
///
/// All writes execute atomically in SQLite transactions and record
/// `riwayat_perubahan` entries. Existing rules are closed (not deleted or
/// overwritten) when replaced on a new start date (`UC-07-T3`).
class DeductionRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;

  const DeductionRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator;

  /// Saves a new [DeductionRule], automatically closing any active rule with
  /// the same `(nama, tempat_id, kualitas_id, anggota_id)` scope by setting its
  /// `berlaku_sampai` to the day before [validFrom], and logs `riwayat_perubahan`.
  Future<DeductionRule> saveRule({
    required String businessId,
    String? locationId,
    String? qualityId,
    String? memberId,
    required String name,
    required DeductionMethod method,
    required int value,
    required String validFrom,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Deduction name cannot be empty');
    }
    if (value < 0) {
      throw ArgumentError.value(value, 'value', 'Deduction value must be >= 0');
    }
    if (parseYmdDate(validFrom) == null) {
      throw ArgumentError.value(validFrom, 'validFrom', 'Invalid YYYY-MM-DD');
    }

    final now = _clock.nowIsoUtc();
    final newId = _idGenerator.nextId();
    final closeUntilYmd = previousDayYmd(validFrom);

    final existingRows = await _db.getAll(
      '''
      SELECT id, berlaku_dari, berlaku_sampai
      FROM aturan_potongan
      WHERE bisnis_id = ?
        AND LOWER(TRIM(nama)) = LOWER(?)
        AND ((tempat_id IS NULL AND ? IS NULL) OR tempat_id = ?)
        AND ((kualitas_id IS NULL AND ? IS NULL) OR kualitas_id = ?)
        AND ((anggota_id IS NULL AND ? IS NULL) OR anggota_id = ?)
        AND (berlaku_sampai IS NULL OR berlaku_sampai >= ?)
        AND berlaku_dari <= ?
      ''',
      [
        businessId,
        cleanName,
        locationId,
        locationId,
        qualityId,
        qualityId,
        memberId,
        memberId,
        validFrom,
        validFrom,
      ],
    );

    await _db.writeTransaction((tx) async {
      // Close overlapping older rules one day before the new rule starts.
      for (final old in existingRows) {
        final oldId = old['id'] as String;
        final oldUntil = old['berlaku_sampai'] as String?;
        final oldFrom = old['berlaku_dari'] as String;
        // Never set berlaku_sampai before berlaku_dari; if same-day replacement,
        // close on validFrom or leave tie-breaking to createdAt.
        final targetUntil = closeUntilYmd.compareTo(oldFrom) >= 0
            ? closeUntilYmd
            : oldFrom;
        await tx.execute(
          'UPDATE aturan_potongan SET berlaku_sampai = ? WHERE id = ?',
          [targetUntil, oldId],
        );
        await tx.execute(
          '''
          INSERT INTO riwayat_perubahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
          ) VALUES (?, ?, ?, ?, ?, 'aturan_potongan', ?, 'berlaku_sampai', ?, ?)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            businessId,
            oldId,
            oldUntil,
            targetUntil,
          ],
        );
      }

      await tx.execute(
        '''
        INSERT INTO aturan_potongan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tempat_id, kualitas_id, anggota_id,
          nama, cara, nilai, berlaku_dari, berlaku_sampai
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
        ''',
        [
          newId,
          now,
          actorAccountId,
          deviceCode,
          businessId,
          locationId,
          qualityId,
          memberId,
          cleanName,
          method.dbValue,
          value,
          validFrom,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
        ) VALUES (?, ?, ?, ?, ?, 'aturan_potongan', ?, 'nilai', NULL, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          businessId,
          newId,
          '$cleanName:${method.dbValue}:$value',
        ],
      );
    });

    return DeductionRule(
      id: newId,
      businessId: businessId,
      locationId: locationId,
      qualityId: qualityId,
      memberId: memberId,
      name: cleanName,
      method: method,
      value: value,
      validFrom: validFrom,
      validUntil: null,
      createdAt: now,
    );
  }

  /// Lists all deduction rules for [businessId], newest first.
  Future<List<DeductionRule>> listRules({
    required String businessId,
    bool activeOnlyOnDate = false,
    String? dateYmd,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT id, bisnis_id, tempat_id, kualitas_id, anggota_id,
             nama, cara, nilai, berlaku_dari, berlaku_sampai, dibuat_pada
      FROM aturan_potongan
      WHERE bisnis_id = ?
      ORDER BY berlaku_dari DESC, dibuat_pada DESC
      ''',
      [businessId],
    );
    final rules = rows.map(_mapRow).toList(growable: false);
    if (activeOnlyOnDate && dateYmd != null) {
      return rules.where((r) => r.isEffectiveOn(dateYmd)).toList(growable: false);
    }
    return rules;
  }

  /// Resolves the effective deduction rules for a specific weighing context
  /// by reading from SQLite and applying [selectDeductionRules].
  Future<List<DeductionRule>> resolveRulesForWeighing({
    required String businessId,
    required String dateYmd,
    String? locationId,
    String? qualityId,
    String? memberId,
  }) async {
    final all = await listRules(businessId: businessId);
    return selectDeductionRules(
      rules: all,
      businessId: businessId,
      dateYmd: dateYmd,
      locationId: locationId,
      qualityId: qualityId,
      memberId: memberId,
    );
  }

  /// Updates deduction-related settings on `bisnis` (`pembulatan_gram`,
  /// `boleh_ubah_potongan`, `batas_potongan_bp`) and writes `riwayat_perubahan`
  /// in one transaction (`UC-07-T5`).
  Future<void> updateBusinessDeductionSettings({
    required String businessId,
    required int roundingGram,
    required bool canOverrideDeduction,
    int? maxDeductionBp,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (roundingGram != 0 && roundingGram != 100 && roundingGram != 1000) {
      throw ArgumentError.value(
        roundingGram,
        'roundingGram',
        'Must be 0, 100, or 1000',
      );
    }
    if (maxDeductionBp != null && (maxDeductionBp <= 0 || maxDeductionBp > 10000)) {
      throw ArgumentError.value(
        maxDeductionBp,
        'maxDeductionBp',
        'Must be between 1 and 10000 basis points',
      );
    }

    final existing = await _db.get(
      '''
      SELECT pembulatan_gram, boleh_ubah_potongan, batas_potongan_bp
      FROM bisnis
      WHERE id = ?
      ''',
      [businessId],
    );
    final oldRounding = (existing['pembulatan_gram'] as int?) ?? 0;
    final oldCanOverride = ((existing['boleh_ubah_potongan'] as int?) ?? 0) == 1;
    final oldMaxBp = existing['batas_potongan_bp'] as int?;
    final effectiveMaxBp = canOverrideDeduction ? maxDeductionBp : null;

    final now = _clock.nowIsoUtc();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE bisnis
        SET pembulatan_gram = ?,
            boleh_ubah_potongan = ?,
            batas_potongan_bp = ?
        WHERE id = ?
        ''',
        [
          roundingGram,
          canOverrideDeduction ? 1 : 0,
          effectiveMaxBp,
          businessId,
        ],
      );

      Future<void> logIfChanged(String column, Object? oldVal, Object? newVal) async {
        if (oldVal == newVal) return;
        await tx.execute(
          '''
          INSERT INTO riwayat_perubahan (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
          ) VALUES (?, ?, ?, ?, ?, 'bisnis', ?, ?, ?, ?)
          ''',
          [
            _idGenerator.nextId(),
            now,
            actorAccountId,
            deviceCode,
            businessId,
            businessId,
            column,
            oldVal?.toString(),
            newVal?.toString(),
          ],
        );
      }

      await logIfChanged('pembulatan_gram', oldRounding, roundingGram);
      await logIfChanged(
        'boleh_ubah_potongan',
        oldCanOverride ? '1' : '0',
        canOverrideDeduction ? '1' : '0',
      );
      await logIfChanged('batas_potongan_bp', oldMaxBp, effectiveMaxBp);
    });
  }

  DeductionRule _mapRow(Map<String, Object?> row) {
    return DeductionRule(
      id: row['id'] as String,
      businessId: row['bisnis_id'] as String,
      locationId: row['tempat_id'] as String?,
      qualityId: row['kualitas_id'] as String?,
      memberId: row['anggota_id'] as String?,
      name: row['nama'] as String,
      method: DeductionMethod.fromDbValue(row['cara'] as String),
      value: row['nilai'] as int,
      validFrom: row['berlaku_dari'] as String,
      validUntil: row['berlaku_sampai'] as String?,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
    );
  }
}

final deductionRepositoryProvider = Provider<DeductionRepository>((ref) {
  return DeductionRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
