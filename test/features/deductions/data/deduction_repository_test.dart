import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;
  late SequenceIdGenerator idGen;
  late BusinessRepository businessRepo;
  late DeductionRepository repo;

  const actorId = 'acc-1';
  const deviceCode = 'K7QD';

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_ded_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'ded.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 28, 8, 0, 0));
    idGen = SequenceIdGenerator();
    businessRepo = BusinessRepository(db: db, clock: clock, idGenerator: idGen);
    repo = DeductionRepository(db: db, clock: clock, idGenerator: idGen);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('UC-07-T3 & K3: replacing a rule closes old rule day before without deleting it and logs history', () async {
    final business = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );

    final rule1 = await repo.saveRule(
      businessId: business.id,
      name: 'Air',
      method: DeductionMethod.percent,
      value: 500,
      validFrom: '2026-12-01',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    clock.advance(const Duration(hours: 2));

    final rule2 = await repo.saveRule(
      businessId: business.id,
      name: 'Air',
      method: DeductionMethod.percent,
      value: 700,
      validFrom: '2026-12-29',
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    // Old rule is NOT deleted; it is closed on 2026-12-28 (day before 2026-12-29).
    final allRules = await repo.listRules(businessId: business.id);
    expect(allRules, hasLength(2));
    final oldAfter = allRules.firstWhere((r) => r.id == rule1.id);
    expect(oldAfter.validUntil, '2026-12-28');
    final newAfter = allRules.firstWhere((r) => r.id == rule2.id);
    expect(newAfter.validUntil, isNull);

    // K3: Weighing on 2026-12-28 still resolves 5%, while 2026-12-29 resolves 7%.
    final resolvedToday = await repo.resolveRulesForWeighing(
      businessId: business.id,
      dateYmd: '2026-12-28',
    );
    expect(resolvedToday.single.value, 500);

    final resolvedTomorrow = await repo.resolveRulesForWeighing(
      businessId: business.id,
      dateYmd: '2026-12-29',
    );
    expect(resolvedTomorrow.single.value, 700);

    // History records both the closure and the new rule.
    final history = await businessRepo.listChangeHistory(business.id);
    expect(
      history.where((h) => h.table == 'aturan_potongan'),
      isNotEmpty,
    );
  });

  test('UC-07-T5: updates rounding, allow-override toggle, and max deduction limit with history', () async {
    final business = await businessRepo.createBusinessWithDefaults(
      ownerAccountId: actorId,
      deviceCode: deviceCode,
      businessName: 'Timbangan Karet',
      commodity: Commodity.rubber,
      firstLocationName: 'Rumah Yu Sri',
    );

    await repo.updateBusinessDeductionSettings(
      businessId: business.id,
      roundingGram: 100,
      canOverrideDeduction: true,
      maxDeductionBp: 1500,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    var updated = await businessRepo.getPrimaryBusiness(actorId);
    expect(updated!.roundingGram, 100);
    expect(updated.canOverrideDeduction, isTrue);
    expect(updated.maxDeductionBp, 1500);

    // Disabling override clears maxDeductionBp and logs history.
    await repo.updateBusinessDeductionSettings(
      businessId: business.id,
      roundingGram: 0,
      canOverrideDeduction: false,
      maxDeductionBp: 1500,
      actorAccountId: actorId,
      deviceCode: deviceCode,
    );

    updated = await businessRepo.getPrimaryBusiness(actorId);
    expect(updated!.roundingGram, 0);
    expect(updated.canOverrideDeduction, isFalse);
    expect(updated.maxDeductionBp, isNull);

    final history = await businessRepo.listChangeHistory(business.id);
    expect(
      history.any((h) => h.table == 'bisnis' && h.column == 'boleh_ubah_potongan'),
      isTrue,
    );
  });
}
