import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _RecordingPhotoUploader implements PhotoUploader {
  final List<({String localPath, String serverPath})> uploaded = [];
  bool shouldFail = false;

  @override
  Future<void> upload({
    required String localPath,
    required String serverPath,
  }) async {
    if (shouldFail) {
      throw const SocketException('Offline');
    }
    uploaded.add((localPath: localPath, serverPath: serverPath));
  }
}

void main() {
  late Directory tempDir;
  late PowerSyncDatabase db;
  late FixedClock clock;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('bt_photo_sync_');
    db = await openLocalDatabase(path: p.join(tempDir.path, 'photo_sync.db'));
    clock = FixedClock(DateTime.utc(2026, 12, 31, 6, 30, 0));
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('kEvidencePhotoBucket matches server Edge Functions (foto-bukti)', () {
    expect(kEvidencePhotoBucket, 'foto-bukti');
  });

  test(
    'PhotoQueueService handles null path_server, uploads, and rewrites parent foto_path to server storage key',
    () async {
      final localFile = p.join(tempDir.path, 'harvest_local.jpg');
      await File(localFile).writeAsBytes([0xFF, 0xD8, 0xFF, 0xD9]);
      final now = clock.nowIsoUtc();

      await db.execute(
        '''
        INSERT INTO panen (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, garapan_id, waktu, foto_path, lokasi_tiruan, keadaan
        ) VALUES ('panen-1', ?, 'worker-1', 'HP01', 'plot-1', 'gar-1', ?, ?, 0, 'belum_dijual')
        ''',
        [now, now, localFile],
      );
      // Simulate legacy row where path_server was NULL.
      await db.execute(
        '''
        INSERT INTO antrean_foto (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
        ) VALUES ('q-1', ?, 'worker-1', 'HP01', 'panen', 'panen-1', ?, NULL, 0, NULL)
        ''',
        [now, localFile],
      );

      final uploader = _RecordingPhotoUploader();
      final queueService = PhotoQueueService(
        db: db,
        compressor: const PassThroughPhotoCompressor(),
        uploader: uploader,
        clock: clock,
        idGenerator: SequenceIdGenerator(),
        resolvePhotoDirectory: () async => tempDir.path,
        currentAccountId: () => 'worker-1',
        currentDeviceCode: () => 'HP01',
      );
      final runner = PhotoSyncRunner(
        queueService: queueService,
        initialRetryDelay: const Duration(hours: 1),
      );
      addTearDown(runner.dispose);

      // Fail once offline -> remains pending with attempt count 1.
      uploader.shouldFail = true;
      expect(await runner.triggerUpload(), 0);
      final pendingAfterFail = await queueService.listPending();
      expect(pendingAfterFail.length, 1);
      expect(pendingAfterFail.single.attempts, 1);
      expect(pendingAfterFail.single.serverPath, 'panen/q-1.jpg');

      // Signal returns -> uploads and rewrites panen.foto_path to serverPath.
      uploader.shouldFail = false;
      expect(await runner.triggerUpload(), 1);
      expect(uploader.uploaded.length, 1);
      expect(uploader.uploaded.single.serverPath, 'panen/q-1.jpg');
      expect(await queueService.listPending(), isEmpty);

      final panenRow = await db.get(
        'SELECT foto_path FROM panen WHERE id = ?',
        ['panen-1'],
      );
      expect(panenRow['foto_path'], 'panen/q-1.jpg');

      final queueRow = await db.get(
        'SELECT path_server, terkirim_pada FROM antrean_foto WHERE id = ?',
        ['q-1'],
      );
      expect(queueRow['path_server'], 'panen/q-1.jpg');
      expect(queueRow['terkirim_pada'], isNotNull);
    },
  );
}
