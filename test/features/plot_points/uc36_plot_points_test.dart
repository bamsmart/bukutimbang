import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/plot_points/data/plot_point_repository.dart';
import 'package:bukutimbang/features/plot_points/domain/plot_point_models.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

class _Clock implements Clock {
  DateTime now = DateTime.utc(2026, 7, 2, 3);
  @override
  DateTime nowUtc() => now;
  @override
  String nowIsoUtc() => now.toIso8601String();
}

class _SeqId implements IdGenerator {
  int _n = 0;
  @override
  String nextId() => 'id-${(++_n).toString().padLeft(4, '0')}';
}

const _lat = -1.5;
const _lng = 102.5;

/// Moves [meters] north. One degree of latitude is about 111.195 km.
double _north(double meters) => _lat + meters / 111195;

void main() {
  test('K3 dan K4: jarak dikurangi ketelitian lokasi', () {
    bool far(double meters, double? accuracy) => isPointPhotoTooFar(
      pointLat: _lat,
      pointLng: _lng,
      photoLat: _north(meters),
      photoLng: _lng,
      accuracyMeters: accuracy,
    );
    expect(far(120, 20), isTrue);
    expect(far(60, 20), isFalse);
    expect(far(60, null), isTrue);
    expect(
      isPointPhotoTooFar(
        pointLat: null,
        pointLng: null,
        photoLat: _lat,
        photoLng: _lng,
        accuracyMeters: 5,
      ),
      isFalse,
    );
  });

  group('Repositori titik', () {
    late Directory dir;
    late PowerSyncDatabase db;
    late _Clock clock;
    late PlotPointRepository repo;
    late String plotId;
    late String tenancyId;
    late PlotPoint point;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('uc36_');
      db = await openLocalDatabase(path: p.join(dir.path, 'a.sqlite'));
      clock = _Clock();
      final ids = _SeqId();
      final reg = await PlotRepository(db: db, idGenerator: ids, clock: clock)
          .registerPlotWithTenancy(
            ownerAccountId: 'owner-1',
            ownerName: 'Pemilik',
            deviceCode: 'dev-o',
            plotName: 'Kebun A',
            commodity: PlotCommodity.oilPalm,
            areaM2: 20000,
            workerSetupMode: WorkerSetupMode.noPhone,
            workerName: 'Budi',
            ownerShareBp: 5000,
          );
      plotId = reg.plot.id;
      tenancyId = reg.tenancy.id;
      await db.execute(
        'UPDATE garapan SET penggarap_akun_id = ? WHERE id = ?',
        ['worker-1', tenancyId],
      );
      repo = PlotPointRepository(db: db, idGenerator: ids, clock: clock);
      point = await repo.addPoint(
        plotId: plotId,
        actorAccountId: 'owner-1',
        deviceCode: 'dev-o',
        number: 4,
        lat: _lat,
        lng: _lng,
      );
    });

    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    /// Stands in for the server, the only creator of requests.
    Future<void> request(String id, String at) => db.execute(
      '''
      INSERT INTO cek_titik (
        id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, garapan_id, titik_id,
        diminta_pada, batas_pada, lokasi_tiruan
      ) VALUES (?, ?, 'owner-1', 'server', ?, ?, ?, ?, ?, 0)
      ''',
      [
        id,
        at,
        plotId,
        tenancyId,
        point.id,
        at,
        DateTime.parse(at).add(const Duration(days: 3)).toIso8601String(),
      ],
    );

    Future<bool> answer(
      String id, {
      double meters = 0,
      bool boardMissing = false,
    }) => repo.answerWithPhoto(
      checkId: id,
      actorAccountId: 'worker-1',
      deviceCode: 'dev-w',
      photoPath: '/hp/$id.jpg',
      boardMissing: boardMissing,
      lat: _north(meters),
      lng: _lng,
      accuracyMeters: 20,
    );

    Future<List<Map<String, dynamic>>> questions() =>
        db.getAll('SELECT jenis, cek_titik_id, garapan_id FROM pemeriksaan');

    test('nomor kembar dan pengaturan oleh penggarap ditolak', () async {
      Future<void> add(String actor, int number) => repo.addPoint(
        plotId: plotId,
        actorAccountId: actor,
        deviceCode: 'd',
        number: number,
      );
      await expectLater(add('owner-1', 4), throwsStateError);
      await expectLater(add('worker-1', 5), throwsStateError);
      await repo.deactivatePoint(pointId: point.id, actorAccountId: 'owner-1');
      await add('owner-1', 4);
      expect(await repo.listPoints(plotId), hasLength(1));
    });

    test('K5: foto tanpa sinyal tersimpan dan masuk antrean', () async {
      await request('c1', '2026-07-01T00:00:00.000Z');
      expect(await repo.listChecks(tenancyId, onlyOpen: true), hasLength(1));
      expect(await answer('c1', meters: 60), isFalse);
      expect(await repo.listChecks(tenancyId, onlyOpen: true), isEmpty);
      final queue = await db.getAll('SELECT * FROM antrean_foto');
      expect(queue.single['tabel'], 'cek_titik');
      expect(queue.single['baris_id'], 'c1');
      expect(queue.single['path_server'], startsWith('cek_titik/'));
      expect(await questions(), isEmpty);
      await expectLater(answer('c1'), throwsStateError);
    });

    test('K3: foto 120 meter dari titik menjadi pertanyaan', () async {
      await request('c1', '2026-07-01T00:00:00.000Z');
      expect(await answer('c1', meters: 120), isTrue);
      expect((await questions()).single, {
        'jenis': 'titik_jauh',
        'cek_titik_id': 'c1',
        'garapan_id': tenancyId,
      });
    });

    test('papan tidak ada menandai titik sampai foto berikutnya', () async {
      await request('c1', '2026-07-01T00:00:00.000Z');
      await answer('c1', boardMissing: true);
      expect((await repo.listPoints(plotId)).single.needsNewBoard, isTrue);
      clock.now = DateTime.utc(2026, 8, 2);
      await request('c2', '2026-08-01T00:00:00.000Z');
      await answer('c2');
      expect((await repo.listPoints(plotId)).single.needsNewBoard, isFalse);
    });

    test(
      'terendam dijawab tanpa foto, papan hilang tetap perlu foto',
      () async {
        await request('c1', '2026-07-01T00:00:00.000Z');
        Future<void> unreachable(PointProblem problem) =>
            repo.answerUnreachable(
              checkId: 'c1',
              actorAccountId: 'worker-1',
              problem: problem,
            );
        await expectLater(
          unreachable(PointProblem.boardMissing),
          throwsArgumentError,
        );
        await unreachable(PointProblem.flooded);
        final check = (await repo.listChecks(tenancyId)).single;
        expect(check.isAnswered, isTrue);
        expect(check.takenAt, isNull);
        expect(await db.getAll('SELECT id FROM antrean_foto'), isEmpty);
      },
    );

    test('foto pertama, foto lama, dan titik terlewat terbaca benar', () async {
      await request('c1', '2026-07-01T00:00:00.000Z');
      await answer('c1');
      expect((await repo.listChecks(tenancyId)).single.previousPhotoPath, null);
      await request('c2', '2026-08-01T00:00:00.000Z');
      final latest = (await repo.listChecks(tenancyId)).first;
      expect(latest.id, 'c2');
      expect(latest.previousPhotoPath, '/hp/c1.jpg');
      expect(latest.isMissed(DateTime.utc(2026, 8, 3)), isFalse);
      expect(latest.isMissed(DateTime.utc(2026, 8, 5)), isTrue);
    });

    test('pemilik menilai Baik atau Tanyakan, sekali saja', () async {
      await request('c1', '2026-07-01T00:00:00.000Z');
      await request('c2', '2026-07-01T00:00:00.000Z');
      Future<void> review(String id, String actor, [String? question]) =>
          repo.review(
            checkId: id,
            actorAccountId: actor,
            deviceCode: 'd',
            question: question,
          );
      await expectLater(review('c1', 'owner-1'), throwsStateError);
      await answer('c1');
      await answer('c2');
      await expectLater(review('c1', 'worker-1'), throwsStateError);
      await review('c1', 'owner-1');
      expect(await questions(), isEmpty);
      await expectLater(review('c1', 'owner-1'), throwsStateError);
      await review('c2', 'owner-1', 'Rumputnya masih tinggi?');
      expect((await questions()).single['jenis'], 'titik_ditanyakan');
      expect(
        (await repo.listChecks(tenancyId)).every((c) => c.isReviewed),
        isTrue,
      );
    });
  });
}
