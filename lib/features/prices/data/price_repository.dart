import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';

/// Input pair for saving a quality's price per kg inside a price plan batch.
class QualityPriceInput {
  final String qualityId;
  final int pricePerKg;

  const QualityPriceInput({
    required this.qualityId,
    required this.pricePerKg,
  });
}

/// Exception thrown when attempting to save a price plan with an invalid date
/// range (e.g. 2 to 6 days, end before start, or invalid date format).
class InvalidPriceRangeException implements Exception {
  final PriceRangeError error;
  final int? inclusiveDays;

  const InvalidPriceRangeException(this.error, {this.inclusiveDays});

  @override
  String toString() =>
      'InvalidPriceRangeException($error, inclusiveDays: $inclusiveDays)';
}

/// Repository for `harga` (price plans) backed by the local PowerSync SQLite
/// database. All operations work offline.
class PriceRepository {
  final PowerSyncDatabase _db;
  final Clock _clock;
  final IdGenerator _idGenerator;

  const PriceRepository({
    required PowerSyncDatabase db,
    required Clock clock,
    required IdGenerator idGenerator,
  }) : _db = db,
       _clock = clock,
       _idGenerator = idGenerator;

  /// Saves one or more quality price plans for the same date range and
  /// location scope atomically in a single transaction.
  ///
  /// Existing `nota` and `timbangan` rows are never modified (K3).
  Future<List<PricePlan>> savePricePlans({
    required String businessId,
    required String? locationId,
    required String validFrom,
    required String validUntil,
    required List<QualityPriceInput> qualityPrices,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final rangeValidation = validatePriceDateRange(
      validFrom: validFrom,
      validUntil: validUntil,
    );
    if (!rangeValidation.isValid) {
      throw InvalidPriceRangeException(
        rangeValidation.error!,
        inclusiveDays: rangeValidation.inclusiveDays,
      );
    }

    if (qualityPrices.isEmpty) {
      throw ArgumentError.value(
        qualityPrices,
        'qualityPrices',
        'At least one quality price is required',
      );
    }

    for (final entry in qualityPrices) {
      if (!isValidPricePerKg(entry.pricePerKg)) {
        throw ArgumentError.value(
          entry.pricePerKg,
          'pricePerKg',
          'Price per kg must be greater than zero',
        );
      }
    }

    final now = _clock.nowIsoUtc();
    final created = <PricePlan>[];

    await _db.writeTransaction((tx) async {
      for (final entry in qualityPrices) {
        final id = _idGenerator.nextId();
        await tx.execute(
          '''
          INSERT INTO harga (
            id, dibuat_pada, dibuat_oleh, kode_hp,
            bisnis_id, tempat_id, kualitas_id,
            berlaku_dari, berlaku_sampai, harga_per_kg
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            id,
            now,
            actorAccountId,
            deviceCode,
            businessId,
            locationId,
            entry.qualityId,
            validFrom,
            validUntil,
            entry.pricePerKg,
          ],
        );

        created.add(
          PricePlan(
            id: id,
            businessId: businessId,
            locationId: locationId,
            qualityId: entry.qualityId,
            validFrom: validFrom,
            validUntil: validUntil,
            pricePerKg: entry.pricePerKg,
            createdAt: now,
          ),
        );
      }
    });

    return List.unmodifiable(created);
  }

  /// Convenience helper to save a single [PricePlan].
  Future<PricePlan> savePricePlan({
    required String businessId,
    required String? locationId,
    required String qualityId,
    required String validFrom,
    required String validUntil,
    required int pricePerKg,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    final saved = await savePricePlans(
      businessId: businessId,
      locationId: locationId,
      validFrom: validFrom,
      validUntil: validUntil,
      qualityPrices: [
        QualityPriceInput(qualityId: qualityId, pricePerKg: pricePerKg),
      ],
      actorAccountId: actorAccountId,
      deviceCode: deviceCode,
    );
    return saved.single;
  }

  /// Lists price plans for [businessId], optionally filtered by [qualityId]
  /// and/or overlapping a date window `[windowStartYmd, windowEndYmd]`.
  Future<List<PricePlan>> listPricePlans({
    required String businessId,
    String? qualityId,
    String? windowStartYmd,
    String? windowEndYmd,
  }) async {
    final conditions = <String>['bisnis_id = ?'];
    final args = <Object?>[businessId];

    if (qualityId != null) {
      conditions.add('kualitas_id = ?');
      args.add(qualityId);
    }
    if (windowStartYmd != null) {
      conditions.add('berlaku_sampai >= ?');
      args.add(windowStartYmd);
    }
    if (windowEndYmd != null) {
      conditions.add('berlaku_dari <= ?');
      args.add(windowEndYmd);
    }

    final rows = await _db.getAll(
      '''
      SELECT id, bisnis_id, tempat_id, kualitas_id,
             berlaku_dari, berlaku_sampai, harga_per_kg, dibuat_pada
      FROM harga
      WHERE ${conditions.join(' AND ')}
      ORDER BY berlaku_dari DESC, dibuat_pada DESC
      ''',
      args,
    );

    return rows.map(_mapRow).toList(growable: false);
  }

  /// Resolves the effective price for [dateYmd], [locationId], and [qualityId]
  /// by reading candidate rows from SQLite and delegating resolution to
  /// [findPrice] (`cariHarga`).
  Future<PricePlan?> findEffectivePrice({
    required String businessId,
    required String dateYmd,
    required String? locationId,
    required String qualityId,
  }) async {
    final rows = locationId != null
        ? await _db.getAll(
            '''
            SELECT id, bisnis_id, tempat_id, kualitas_id,
                   berlaku_dari, berlaku_sampai, harga_per_kg, dibuat_pada
            FROM harga
            WHERE bisnis_id = ?
              AND kualitas_id = ?
              AND berlaku_dari <= ?
              AND berlaku_sampai >= ?
              AND (tempat_id IS NULL OR tempat_id = ?)
            ''',
            [businessId, qualityId, dateYmd, dateYmd, locationId],
          )
        : await _db.getAll(
            '''
            SELECT id, bisnis_id, tempat_id, kualitas_id,
                   berlaku_dari, berlaku_sampai, harga_per_kg, dibuat_pada
            FROM harga
            WHERE bisnis_id = ?
              AND kualitas_id = ?
              AND berlaku_dari <= ?
              AND berlaku_sampai >= ?
              AND tempat_id IS NULL
            ''',
            [businessId, qualityId, dateYmd, dateYmd],
          );

    return findPrice(
      plans: rows.map(_mapRow).toList(growable: false),
      dateYmd: dateYmd,
      locationId: locationId,
      qualityId: qualityId,
      businessId: businessId,
    );
  }

  /// Finds existing plans in SQLite that overlap `[validFrom, validUntil]`
  /// for the same quality and location scope.
  Future<List<PricePlan>> findOverlaps({
    required String businessId,
    required String qualityId,
    required String? locationId,
    required String validFrom,
    required String validUntil,
  }) async {
    final candidates = await listPricePlans(
      businessId: businessId,
      qualityId: qualityId,
      windowStartYmd: validFrom,
      windowEndYmd: validUntil,
    );

    return findOverlappingPricePlans(
      existingPlans: candidates,
      qualityId: qualityId,
      locationId: locationId,
      validFrom: validFrom,
      validUntil: validUntil,
      businessId: businessId,
    );
  }

  /// Returns the most recently saved [PricePlan] for [qualityId] in
  /// [businessId], used to detect >20% price outliers (K4).
  Future<PricePlan?> getLastPriceForQuality({
    required String businessId,
    required String qualityId,
  }) async {
    final row = await _db.getOptional(
      '''
      SELECT id, bisnis_id, tempat_id, kualitas_id,
             berlaku_dari, berlaku_sampai, harga_per_kg, dibuat_pada
      FROM harga
      WHERE bisnis_id = ?
        AND kualitas_id = ?
      ORDER BY dibuat_pada DESC
      LIMIT 1
      ''',
      [businessId, qualityId],
    );
    if (row == null) return null;
    return _mapRow(row);
  }

  PricePlan _mapRow(Map<String, Object?> row) {
    return PricePlan(
      id: row['id'] as String,
      businessId: row['bisnis_id'] as String,
      locationId: row['tempat_id'] as String?,
      qualityId: row['kualitas_id'] as String,
      validFrom: row['berlaku_dari'] as String,
      validUntil: row['berlaku_sampai'] as String,
      pricePerKg: row['harga_per_kg'] as int,
      createdAt: (row['dibuat_pada'] as String?) ?? '',
    );
  }
}

final priceRepositoryProvider = Provider<PriceRepository>((ref) {
  return PriceRepository(
    db: ref.watch(databaseProvider),
    clock: ref.watch(clockProvider),
    idGenerator: ref.watch(idGeneratorProvider),
  );
});
