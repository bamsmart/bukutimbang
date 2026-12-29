import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

void main() {
  test('opens local PowerSync DB via Riverpod and writes/reads offline', () async {
    final tempDir = await Directory.systemTemp.createTemp('bukutimbang_db_');
    final dbPath = p.join(tempDir.path, 'test.db');

    late PowerSyncDatabase db;
    try {
      db = await openLocalDatabase(path: dbPath);
    } on Object {
      await tempDir.delete(recursive: true);
      rethrow;
    }

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
      ],
    );

    addTearDown(() async {
      container.dispose();
      await db.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final providedDb = container.read(databaseProvider);
    expect(providedDb.connected, isFalse);

    await providedDb.execute(
      '''
      INSERT INTO akun (id, dibuat_pada, dibuat_oleh, kode_hp, nama, nomor_wa)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [
        '00000000-0000-4000-8000-000000000001',
        '2026-12-28T07:00:00Z',
        '00000000-0000-4000-8000-000000000001',
        'A1B2',
        'Pak Budi',
        '081234567890',
      ],
    );

    final row = await providedDb.get(
      'SELECT id, nama, nomor_wa, kode_hp FROM akun WHERE id = ?',
      ['00000000-0000-4000-8000-000000000001'],
    );

    expect(row['nama'], 'Pak Budi');
    expect(row['nomor_wa'], '081234567890');
    expect(row['kode_hp'], 'A1B2');
  });
}
