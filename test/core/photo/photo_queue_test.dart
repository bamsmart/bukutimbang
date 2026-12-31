import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_availability.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/photo/storage_checker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _FakePhotoUploader implements PhotoUploader {
  bool shouldFail = false;
  final List<String> uploadedServerPaths = [];

  @override
  Future<void> upload({
    required String localPath,
    required String serverPath,
  }) async {
    if (shouldFail) {
      throw const SocketException('No internet');
    }
    expect(File(localPath).existsSync(), isTrue);
    uploadedServerPaths.add(serverPath);
  }
}

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bukutimbang_photo_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'photo.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 20, 8, 0, 0));
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('UC-02-T3: photo uploads after app restart in the middle of queue', () async {
    final uploader = _FakePhotoUploader()..shouldFail = true;
    final photoDir = p.join(tempDir.path, 'photos');

    final serviceBeforeRestart = PhotoQueueService(
      db: db,
      compressor: const PassThroughPhotoCompressor(),
      uploader: uploader,
      clock: clock,
      idGenerator: SequenceIdGenerator(),
      resolvePhotoDirectory: () async => photoDir,
      currentAccountId: () => 'acc-1',
      currentDeviceCode: () => 'K7QD',
    );

    final queued = await serviceBeforeRestart.enqueue(
      table: 'nota_luar',
      rowId: 'nl-1',
      rawBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
    );
    expect(queued.localPath, endsWith('${queued.id}.jpg'));
    expect(File(queued.localPath).existsSync(), isTrue);

    // First attempt fails (offline).
    expect(await serviceBeforeRestart.processPending(), 0);
    final pendingAfterFail = await serviceBeforeRestart.listPending();
    expect(pendingAfterFail.length, 1);
    expect(pendingAfterFail.single.attempts, 1);

    // Simulate app restart with a fresh PhotoQueueService instance.
    uploader.shouldFail = false;
    final serviceAfterRestart = PhotoQueueService(
      db: db,
      compressor: const PassThroughPhotoCompressor(),
      uploader: uploader,
      clock: clock,
      idGenerator: SequenceIdGenerator(),
      resolvePhotoDirectory: () async => photoDir,
      currentAccountId: () => 'acc-1',
      currentDeviceCode: () => 'K7QD',
    );

    expect(await serviceAfterRestart.processPending(), 1);
    expect(uploader.uploadedServerPaths, [queued.serverPath]);
    expect(await serviceAfterRestart.listPending(), isEmpty);
  });

  test('UC-22: foto nota dan foto barang datang mengisi kolomnya masing-masing', () async {
    final service = PhotoQueueService(
      db: db,
      compressor: const PassThroughPhotoCompressor(),
      uploader: _FakePhotoUploader(),
      clock: clock,
      idGenerator: SequenceIdGenerator(),
      resolvePhotoDirectory: () async => p.join(tempDir.path, 'photos'),
      currentAccountId: () => 'acc-1',
      currentDeviceCode: () => 'K7QD',
    );
    final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
    final receipt = await service.enqueue(
      table: 'biaya_kebun',
      rowId: 'b-1',
      rawBytes: bytes,
    );
    final goods = await service.enqueue(
      table: 'biaya_kebun',
      rowId: 'b-1',
      rawBytes: bytes,
    );
    await db.execute(
      'INSERT INTO biaya_kebun (id, foto_path, foto_terima_path) '
      'VALUES (?, ?, ?)',
      ['b-1', receipt.localPath, goods.localPath],
    );
    expect(await service.processPending(), 2);
    final row = await db.get(
      "SELECT foto_path, foto_terima_path FROM biaya_kebun WHERE id = 'b-1'",
    );
    expect(row['foto_path'], receipt.serverPath);
    expect(row['foto_terima_path'], goods.serverPath);
    expect(receipt.serverPath, isNot(goods.serverPath));
  });

  test('UC-02-T6: storage checker flags low memory and aggressive photo shrink', () {
    final plenty = evaluateStorageSpace(freeBytes: 500 * 1024 * 1024);
    expect(plenty.isLowStorage, isFalse);
    expect(plenty.shouldShrinkPhotosAggressively, isFalse);

    final low = evaluateStorageSpace(freeBytes: 40 * 1024 * 1024);
    expect(low.isLowStorage, isTrue);
    expect(low.shouldShrinkPhotosAggressively, isTrue);
  });

  test('UC-02-T7 & K4: distinguishes uploading photo, missing photo, and >7-day overdue', () {
    final created = DateTime.utc(2026, 12, 1, 8, 0, 0);

    // No photo attached.
    expect(
      evaluatePhotoAvailability(
        photoPath: null,
        existsOnServer: false,
        recordCreatedAtUtc: created,
        nowUtc: DateTime.utc(2026, 12, 2),
      ),
      PhotoAvailability.noPhoto,
    );

    // K4: Photo path set, not on server yet, within 7 days -> uploading (NOT missing).
    expect(
      evaluatePhotoAvailability(
        photoPath: 'nota_luar/abc.jpg',
        existsOnServer: false,
        recordCreatedAtUtc: created,
        nowUtc: DateTime.utc(2026, 12, 4),
      ),
      PhotoAvailability.uploading,
    );

    // Still missing after 7 full days -> overdue (triggers pemeriksaan).
    expect(
      evaluatePhotoAvailability(
        photoPath: 'nota_luar/abc.jpg',
        existsOnServer: false,
        recordCreatedAtUtc: created,
        nowUtc: DateTime.utc(2026, 12, 8, 8, 0, 0),
      ),
      PhotoAvailability.overdueAfterSevenDays,
    );

    // Exists on server -> available.
    expect(
      evaluatePhotoAvailability(
        photoPath: 'nota_luar/abc.jpg',
        existsOnServer: true,
        recordCreatedAtUtc: created,
        nowUtc: DateTime.utc(2026, 12, 10),
      ),
      PhotoAvailability.available,
    );
  });
}
