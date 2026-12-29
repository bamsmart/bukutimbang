import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Repository for `bisnis`, `tempat`, `kualitas`, `peran_pengguna`, and
/// `riwayat_perubahan`. All multi-table writes execute in a single transaction.
class BusinessRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;

  const BusinessRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator;

  /// Creates `bisnis`, initial `tempat`, default `kualitas` ("Umum"), and
  /// `peran_pengguna` ("pemilik_bisnis") atomically in one transaction.
  Future<Business> createBusinessWithDefaults({
    required String ownerAccountId,
    required String deviceCode,
    required String businessName,
    required Commodity commodity,
    required String firstLocationName,
    String defaultQualityName = 'Umum',
    Future<void> Function()? onBeforeCommitForTest,
  }) async {
    final validation = validateBusinessSetup(
      businessName: businessName,
      commodity: commodity,
      firstLocationName: firstLocationName,
      defaultQualityName: defaultQualityName,
    );
    if (!validation.isValid) {
      throw ArgumentError('Invalid business setup input');
    }

    final now = _clock.nowIsoUtc();
    final businessId = _idGenerator.nextId();
    final locationId = _idGenerator.nextId();
    final qualityId = _idGenerator.nextId();
    final roleId = _idGenerator.nextId();
    final cleanName = businessName.trim();
    final cleanLocation = firstLocationName.trim();
    final cleanQuality = defaultQualityName.trim();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO bisnis (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          nama, komoditas, pemilik_akun_id,
          pembulatan_gram, boleh_ubah_potongan
        ) VALUES (?, ?, ?, ?, ?, ?, ?, 0, 1)
        ''',
        [
          businessId,
          now,
          ownerAccountId,
          deviceCode,
          cleanName,
          commodity.dbValue,
          ownerAccountId,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO tempat (
          id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif
        ) VALUES (?, ?, ?, ?, ?, ?, 1)
        ''',
        [
          locationId,
          now,
          ownerAccountId,
          deviceCode,
          businessId,
          cleanLocation,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO kualitas (
          id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif
        ) VALUES (?, ?, ?, ?, ?, ?, 1)
        ''',
        [
          qualityId,
          now,
          ownerAccountId,
          deviceCode,
          businessId,
          cleanQuality,
        ],
      );

      await tx.execute(
        '''
        INSERT INTO peran_pengguna (
          id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, akun_id, peran
        ) VALUES (?, ?, ?, ?, ?, ?, 'pemilik_bisnis')
        ''',
        [
          roleId,
          now,
          ownerAccountId,
          deviceCode,
          businessId,
          ownerAccountId,
        ],
      );

      if (onBeforeCommitForTest != null) {
        await onBeforeCommitForTest();
      }
    });

    return Business(
      id: businessId,
      name: cleanName,
      commodity: commodity,
      ownerAccountId: ownerAccountId,
      canOverrideDeduction: true,
    );
  }

  Future<Business?> getPrimaryBusiness(String accountId) async {
    var row = await _db.getOptional(
      '''
      SELECT id, nama, komoditas, pemilik_akun_id, pembulatan_gram,
             boleh_ubah_potongan, batas_potongan_bp, wajib_foto_di_atas_gram
      FROM bisnis
      WHERE pemilik_akun_id = ?
      ORDER BY dibuat_pada ASC
      LIMIT 1
      ''',
      [accountId],
    );
    row ??= await _db.getOptional(
      '''
      SELECT b.id, b.nama, b.komoditas, b.pemilik_akun_id, b.pembulatan_gram,
             b.boleh_ubah_potongan, b.batas_potongan_bp, b.wajib_foto_di_atas_gram
      FROM bisnis b
      INNER JOIN peran_pengguna pp ON pp.bisnis_id = b.id
      WHERE pp.akun_id = ?
      ORDER BY pp.dibuat_pada ASC
      LIMIT 1
      ''',
      [accountId],
    );
    if (row == null) return null;
    return Business(
      id: row['id'] as String,
      name: row['nama'] as String,
      commodity: Commodity.fromDbValue(row['komoditas'] as String),
      ownerAccountId: row['pemilik_akun_id'] as String,
      roundingGram: (row['pembulatan_gram'] as int?) ?? 0,
      canOverrideDeduction: ((row['boleh_ubah_potongan'] as int?) ?? 0) == 1,
      maxDeductionBp: row['batas_potongan_bp'] as int?,
      requirePhotoAboveGram: row['wajib_foto_di_atas_gram'] as int?,
    );
  }

  Future<Business?> getBusinessById(String businessId) async {
    final row = await _db.getOptional(
      '''
      SELECT id, nama, komoditas, pemilik_akun_id, pembulatan_gram,
             boleh_ubah_potongan, batas_potongan_bp, wajib_foto_di_atas_gram
      FROM bisnis
      WHERE id = ?
      ''',
      [businessId],
    );
    if (row == null) return null;
    return Business(
      id: row['id'] as String,
      name: row['nama'] as String,
      commodity: Commodity.fromDbValue(row['komoditas'] as String),
      ownerAccountId: row['pemilik_akun_id'] as String,
      roundingGram: (row['pembulatan_gram'] as int?) ?? 0,
      canOverrideDeduction: ((row['boleh_ubah_potongan'] as int?) ?? 0) == 1,
      maxDeductionBp: row['batas_potongan_bp'] as int?,
      requirePhotoAboveGram: row['wajib_foto_di_atas_gram'] as int?,
    );
  }

  /// Renames the business and records a `riwayat_perubahan` row in one
  /// transaction (K3). Existing receipts stay intact.
  Future<void> renameBusiness({
    required String businessId,
    required String newName,
    required String actorAccountId,
    required String deviceCode,
    String? reason,
  }) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(newName, 'newName', 'Name cannot be empty');
    }

    final existing = await _db.get(
      'SELECT nama FROM bisnis WHERE id = ?',
      [businessId],
    );
    final oldName = existing['nama'] as String;
    if (oldName == trimmed) return;

    final now = _clock.nowIsoUtc();
    final historyId = _idGenerator.nextId();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE bisnis SET nama = ? WHERE id = ?',
        [trimmed, businessId],
      );
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, ?, 'bisnis', ?, 'nama', ?, ?, ?)
        ''',
        [
          historyId,
          now,
          actorAccountId,
          deviceCode,
          businessId,
          businessId,
          oldName,
          trimmed,
          reason,
        ],
      );
    });
  }

  /// Attempts to change business commodity. Rejected if any `nota` already
  /// exists for this business.
  Future<void> changeCommodity({
    required String businessId,
    required Commodity newCommodity,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    if (!newCommodity.isSupportedInPhase1) {
      throw ArgumentError('Commodity not yet supported in Phase 1');
    }
    final receiptCountRow = await _db.get(
      'SELECT COUNT(*) AS total FROM nota WHERE bisnis_id = ?',
      [businessId],
    );
    if (((receiptCountRow['total'] as int?) ?? 0) > 0) {
      throw const CommodityLockedException();
    }
    final existing = await _db.get(
      'SELECT komoditas FROM bisnis WHERE id = ?',
      [businessId],
    );
    final oldValue = existing['komoditas'] as String;
    if (oldValue == newCommodity.dbValue) return;

    final now = _clock.nowIsoUtc();
    final historyId = _idGenerator.nextId();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE bisnis SET komoditas = ? WHERE id = ?',
        [newCommodity.dbValue, businessId],
      );
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
        ) VALUES (?, ?, ?, ?, ?, 'bisnis', ?, 'komoditas', ?, ?)
        ''',
        [
          historyId,
          now,
          actorAccountId,
          deviceCode,
          businessId,
          businessId,
          oldValue,
          newCommodity.dbValue,
        ],
      );
    });
  }

  Future<List<WeighingLocation>> listLocations(String businessId) async {
    final rows = await _db.getAll(
      '''
      SELECT t.id, t.bisnis_id, t.nama, t.aktif,
             (
               SELECT COUNT(*)
               FROM sesi_timbang s
               JOIN nota n ON n.sesi_id = s.id
               WHERE s.tempat_id = t.id
             ) AS used_count
      FROM tempat t
      WHERE t.bisnis_id = ?
      ORDER BY t.dibuat_pada ASC
      ''',
      [businessId],
    );
    return rows
        .map(
          (row) => WeighingLocation(
            id: row['id'] as String,
            businessId: row['bisnis_id'] as String,
            name: row['nama'] as String,
            isActive: ((row['aktif'] as int?) ?? 0) == 1,
            isUsedInReceipts: ((row['used_count'] as int?) ?? 0) > 0,
          ),
        )
        .toList(growable: false);
  }

  Future<WeighingLocation> addLocation({
    required String businessId,
    required String name,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Location name cannot be empty');
    }
    final id = _idGenerator.nextId();
    await _db.execute(
      '''
      INSERT INTO tempat (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif
      ) VALUES (?, ?, ?, ?, ?, ?, 1)
      ''',
      [id, _clock.nowIsoUtc(), actorAccountId, deviceCode, businessId, trimmed],
    );
    return WeighingLocation(
      id: id,
      businessId: businessId,
      name: trimmed,
      isActive: true,
    );
  }

  Future<bool> isLocationUsedInReceipts(String locationId) async {
    final row = await _db.get(
      '''
      SELECT COUNT(*) AS total
      FROM sesi_timbang s
      JOIN nota n ON n.sesi_id = s.id
      WHERE s.tempat_id = ?
      ''',
      [locationId],
    );
    return ((row['total'] as int?) ?? 0) > 0;
  }

  Future<void> deleteLocation(String locationId) async {
    if (await isLocationUsedInReceipts(locationId)) {
      throw EntityInUseException('tempat', locationId);
    }
    await _db.execute('DELETE FROM tempat WHERE id = ?', [locationId]);
  }

  Future<void> deactivateLocation({
    required String locationId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final now = _clock.nowIsoUtc();
    final historyId = _idGenerator.nextId();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE tempat SET aktif = 0 WHERE id = ?',
        [locationId],
      );
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
        ) VALUES (?, ?, ?, ?, ?, 'tempat', ?, 'aktif', '1', '0')
        ''',
        [historyId, now, actorAccountId, deviceCode, businessId, locationId],
      );
    });
  }

  Future<List<QualityGrade>> listQualities(String businessId) async {
    final rows = await _db.getAll(
      '''
      SELECT k.id, k.bisnis_id, k.nama, k.aktif,
             (
               SELECT COUNT(*)
               FROM timbangan tb
               WHERE tb.kualitas_id = k.id
             ) AS used_count
      FROM kualitas k
      WHERE k.bisnis_id = ?
      ORDER BY k.dibuat_pada ASC
      ''',
      [businessId],
    );
    return rows
        .map(
          (row) => QualityGrade(
            id: row['id'] as String,
            businessId: row['bisnis_id'] as String,
            name: row['nama'] as String,
            isActive: ((row['aktif'] as int?) ?? 0) == 1,
            isUsedInReceipts: ((row['used_count'] as int?) ?? 0) > 0,
          ),
        )
        .toList(growable: false);
  }

  Future<QualityGrade> addQuality({
    required String businessId,
    required String name,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Quality name cannot be empty');
    }
    final id = _idGenerator.nextId();
    await _db.execute(
      '''
      INSERT INTO kualitas (
        id, dibuat_pada, dibuat_oleh, kode_hp, bisnis_id, nama, aktif
      ) VALUES (?, ?, ?, ?, ?, ?, 1)
      ''',
      [id, _clock.nowIsoUtc(), actorAccountId, deviceCode, businessId, trimmed],
    );
    return QualityGrade(
      id: id,
      businessId: businessId,
      name: trimmed,
      isActive: true,
    );
  }

  Future<bool> isQualityUsedInReceipts(String qualityId) async {
    final row = await _db.get(
      'SELECT COUNT(*) AS total FROM timbangan WHERE kualitas_id = ?',
      [qualityId],
    );
    return ((row['total'] as int?) ?? 0) > 0;
  }

  Future<void> deleteQuality(String qualityId) async {
    if (await isQualityUsedInReceipts(qualityId)) {
      throw EntityInUseException('kualitas', qualityId);
    }
    await _db.execute('DELETE FROM kualitas WHERE id = ?', [qualityId]);
  }

  Future<void> deactivateQuality({
    required String qualityId,
    required String businessId,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final now = _clock.nowIsoUtc();
    final historyId = _idGenerator.nextId();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        'UPDATE kualitas SET aktif = 0 WHERE id = ?',
        [qualityId],
      );
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          bisnis_id, tabel, baris_id, kolom, nilai_lama, nilai_baru
        ) VALUES (?, ?, ?, ?, ?, 'kualitas', ?, 'aktif', '1', '0')
        ''',
        [historyId, now, actorAccountId, deviceCode, businessId, qualityId],
      );
    });
  }

  Future<List<ChangeHistoryEntry>> listChangeHistory(String businessId) async {
    final rows = await _db.getAll(
      '''
      SELECT id, tabel, baris_id, kolom, nilai_lama, nilai_baru, alasan, dibuat_pada
      FROM riwayat_perubahan
      WHERE bisnis_id = ?
      ORDER BY dibuat_pada DESC
      ''',
      [businessId],
    );
    return rows
        .map(
          (row) => ChangeHistoryEntry(
            id: row['id'] as String,
            table: row['tabel'] as String,
            rowId: row['baris_id'] as String,
            column: row['kolom'] as String,
            oldValue: row['nilai_lama'] as String?,
            newValue: row['nilai_baru'] as String?,
            reason: row['alasan'] as String?,
            createdAt: row['dibuat_pada'] as String,
          ),
        )
        .toList(growable: false);
  }
}

final businessRepositoryProvider = Provider<BusinessRepository>((ref) {
  return BusinessRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
