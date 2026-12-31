import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/plot_points/domain/plot_point_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:powersync/powersync.dart';
import 'package:sqlite_async/sqlite_async.dart';

/// Offline-first reads and answers for `UC-36`. The random choice of points
/// happens on the server, so the phone never knows them beforehand.
class PlotPointRepository {
  final PowerSyncDatabase _db;
  final IdGenerator _idGenerator;
  final Clock _clock;

  const PlotPointRepository({
    required PowerSyncDatabase db,
    required IdGenerator idGenerator,
    required Clock clock,
  }) : _db = db,
       _idGenerator = idGenerator,
       _clock = clock;

  // ── Points ─────────────────────────────────────────────────────────────────

  Future<PlotPoint> addPoint({
    required String plotId,
    required String actorAccountId,
    required String deviceCode,
    required int number,
    double? lat,
    double? lng,
  }) async {
    if (number <= 0) throw ArgumentError.value(number, 'number');
    await _requireOwner(plotId, actorAccountId);
    final same = await _db.getOptional(
      'SELECT id FROM titik_kebun '
      'WHERE lahan_id = ? AND nomor = ? AND aktif = 1',
      [plotId, number],
    );
    if (same != null) {
      throw StateError('Nomor $number sudah dipakai di kebun ini.');
    }
    final id = _idGenerator.nextId();
    await _db.execute(
      '''
      INSERT INTO titik_kebun (
        id, dibuat_pada, dibuat_oleh, kode_hp, lahan_id, nomor, lat, lng, aktif
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1)
      ''',
      [
        id,
        _clock.nowIsoUtc(),
        actorAccountId,
        deviceCode,
        plotId,
        number,
        lat,
        lng,
      ],
    );
    return PlotPoint(
      id: id,
      plotId: plotId,
      number: number,
      lat: lat,
      lng: lng,
      isActive: true,
    );
  }

  /// Stops asking for a point. Its earlier photos stay.
  Future<void> deactivatePoint({
    required String pointId,
    required String actorAccountId,
  }) async {
    final row = await _db.get('SELECT lahan_id FROM titik_kebun WHERE id = ?', [
      pointId,
    ]);
    await _requireOwner(row['lahan_id'] as String, actorAccountId);
    await _db.execute('UPDATE titik_kebun SET aktif = 0 WHERE id = ?', [
      pointId,
    ]);
  }

  Future<List<PlotPoint>> listPoints(String plotId) async {
    final rows = await _db.getAll(
      '''
      SELECT t.*, (
        SELECT c.alasan FROM cek_titik c
        WHERE c.titik_id = t.id AND c.waktu IS NOT NULL
        ORDER BY c.waktu DESC LIMIT 1
      ) AS alasan_terakhir
      FROM titik_kebun t
      WHERE t.lahan_id = ? AND t.aktif = 1
      ORDER BY t.nomor ASC
      ''',
      [plotId],
    );
    return [
      for (final r in rows)
        PlotPoint(
          id: r['id'] as String,
          plotId: r['lahan_id'] as String,
          number: r['nomor'] as int,
          lat: (r['lat'] as num?)?.toDouble(),
          lng: (r['lng'] as num?)?.toDouble(),
          isActive: true,
          needsNewBoard:
              r['alasan_terakhir'] == PointProblem.boardMissing.dbValue,
        ),
    ];
  }

  // ── Requests and answers ───────────────────────────────────────────────────

  /// Requests of [tenancyId], newest first. [onlyOpen] keeps unanswered ones.
  Future<List<PointCheck>> listChecks(
    String tenancyId, {
    bool onlyOpen = false,
  }) async {
    final rows = await _db.getAll(
      '''
      SELECT c.*, t.nomor,
        (SELECT p.foto_path FROM cek_titik p
          WHERE p.titik_id = c.titik_id AND p.id != c.id
            AND p.foto_path IS NOT NULL AND p.diminta_pada < c.diminta_pada
          ORDER BY p.diminta_pada DESC LIMIT 1) AS foto_lama,
        (SELECT p.waktu FROM cek_titik p
          WHERE p.titik_id = c.titik_id AND p.id != c.id
            AND p.foto_path IS NOT NULL AND p.diminta_pada < c.diminta_pada
          ORDER BY p.diminta_pada DESC LIMIT 1) AS waktu_lama,
        (EXISTS (SELECT 1 FROM riwayat_perubahan r
           WHERE r.tabel = 'cek_titik' AND r.baris_id = c.id
             AND r.kolom = 'penilaian')) AS dinilai
      FROM cek_titik c JOIN titik_kebun t ON t.id = c.titik_id
      WHERE c.garapan_id = ?
        ${onlyOpen ? 'AND c.waktu IS NULL AND c.alasan IS NULL' : ''}
      ORDER BY c.diminta_pada DESC, t.nomor ASC
      ''',
      [tenancyId],
    );
    return [
      for (final r in rows)
        PointCheck(
          id: r['id'] as String,
          plotId: r['lahan_id'] as String,
          tenancyId: r['garapan_id'] as String,
          pointId: r['titik_id'] as String,
          pointNumber: r['nomor'] as int,
          activityId: r['kegiatan_id'] as String?,
          requestedAt: r['diminta_pada'] as String,
          deadlineAt: r['batas_pada'] as String,
          takenAt: r['waktu'] as String?,
          photoPath: r['foto_path'] as String?,
          problem: PointProblem.fromDbValue(r['alasan'] as String?),
          previousPhotoPath: r['foto_lama'] as String?,
          previousTakenAt: r['waktu_lama'] as String?,
          isReviewed: r['dinilai'] == 1,
        ),
    ];
  }

  /// Photo of the point, or of the tree when [boardMissing]. Works offline
  /// (`K5`). Returns whether the distance became a question (`K3`).
  Future<bool> answerWithPhoto({
    required String checkId,
    required String actorAccountId,
    required String deviceCode,
    required String photoPath,
    bool boardMissing = false,
    double? lat,
    double? lng,
    double? accuracyMeters,
    bool isMockLocation = false,
  }) async {
    final photo = photoPath.trim();
    if (photo.isEmpty) throw ArgumentError('Foto titik wajib diambil');
    final row = await _loadOpenCheck(checkId, actorAccountId);
    final tooFar = isPointPhotoTooFar(
      pointLat: (row['titik_lat'] as num?)?.toDouble(),
      pointLng: (row['titik_lng'] as num?)?.toDouble(),
      photoLat: lat,
      photoLng: lng,
      accuracyMeters: accuracyMeters,
    );
    final now = _clock.nowIsoUtc();
    final queueId = _idGenerator.nextId();
    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        UPDATE cek_titik
        SET waktu = ?, foto_path = ?, lat = ?, lng = ?, lokasi_tiruan = ?,
            alasan = ?
        WHERE id = ?
        ''',
        [
          now,
          photo,
          lat,
          lng,
          isMockLocation ? 1 : 0,
          boardMissing ? PointProblem.boardMissing.dbValue : null,
          checkId,
        ],
      );
      await tx.execute(
        '''
        INSERT INTO antrean_foto (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          tabel, baris_id, path_hp, path_server, percobaan
        ) VALUES (?, ?, ?, ?, 'cek_titik', ?, ?, ?, 0)
        ''',
        [
          queueId,
          now,
          actorAccountId,
          deviceCode,
          checkId,
          photo,
          'cek_titik/$queueId.jpg',
        ],
      );
      if (tooFar) {
        await _insertCheck(
          tx,
          row: row,
          type: 'titik_jauh',
          message:
              'Foto titik nomor ${row['nomor']} diambil agak jauh dari '
              'titiknya. Apakah papannya dipindah?',
          actorAccountId: actorAccountId,
          deviceCode: deviceCode,
          nowIso: now,
        );
      }
    });
    return tooFar;
  }

  /// The point cannot be reached. The server then picks one replacement.
  Future<void> answerUnreachable({
    required String checkId,
    required String actorAccountId,
    required PointProblem problem,
  }) async {
    if (problem == PointProblem.boardMissing) {
      throw ArgumentError('Papan tidak ada tetap perlu foto pohonnya');
    }
    await _loadOpenCheck(checkId, actorAccountId);
    await _db.execute('UPDATE cek_titik SET alasan = ? WHERE id = ?', [
      problem.dbValue,
      checkId,
    ]);
  }

  // ── Owner review ───────────────────────────────────────────────────────────

  /// Baik ([question] null) or Tanyakan. "Baik" is an opinion about the photo
  /// and never a statement that the work was proven.
  Future<void> review({
    required String checkId,
    required String actorAccountId,
    required String deviceCode,
    String? question,
  }) async {
    if (question != null && question.trim().isEmpty) {
      throw ArgumentError('Tulis yang ingin ditanyakan');
    }
    final row = await _loadCheck(checkId);
    if (row['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik kebun yang dapat menilai foto titik.');
    }
    if (row['foto_path'] == null) {
      throw StateError('Titik ini belum ada fotonya.');
    }
    final now = _clock.nowIsoUtc();
    await _db.writeTransaction((tx) async {
      final done = await tx.getOptional(
        "SELECT id FROM riwayat_perubahan WHERE tabel = 'cek_titik' "
        "AND baris_id = ? AND kolom = 'penilaian' LIMIT 1",
        [checkId],
      );
      if (done != null) throw StateError('Foto titik ini sudah dinilai.');
      await tx.execute(
        '''
        INSERT INTO riwayat_perubahan (
          id, dibuat_pada, dibuat_oleh, kode_hp,
          lahan_id, tabel, baris_id, kolom, nilai_lama, nilai_baru, alasan
        ) VALUES (?, ?, ?, ?, ?, 'cek_titik', ?, 'penilaian', '', ?, ?)
        ''',
        [
          _idGenerator.nextId(),
          now,
          actorAccountId,
          deviceCode,
          row['lahan_id'],
          checkId,
          question == null ? 'baik' : 'ditanyakan',
          question?.trim(),
        ],
      );
      if (question == null) return;
      await _insertCheck(
        tx,
        row: row,
        type: 'titik_ditanyakan',
        message: 'Titik nomor ${row['nomor']}: ${question.trim()}',
        actorAccountId: actorAccountId,
        deviceCode: deviceCode,
        nowIso: now,
      );
    });
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Future<void> _requireOwner(String plotId, String actorAccountId) async {
    final row = await _db.getOptional(
      'SELECT pemilik_akun_id FROM lahan WHERE id = ?',
      [plotId],
    );
    if (row == null || row['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Hanya pemilik kebun yang dapat mengatur titik.');
    }
  }

  Future<Map<String, dynamic>> _loadCheck(String checkId) async {
    final row = await _db.getOptional(
      '''
      SELECT c.*, t.nomor, t.lat AS titik_lat, t.lng AS titik_lng,
             l.pemilik_akun_id, g.penggarap_akun_id
      FROM cek_titik c
      JOIN titik_kebun t ON t.id = c.titik_id
      JOIN lahan l ON l.id = c.lahan_id
      JOIN garapan g ON g.id = c.garapan_id
      WHERE c.id = ?
      ''',
      [checkId],
    );
    if (row == null) {
      throw StateError('Permintaan foto tidak ditemukan: $checkId');
    }
    return row;
  }

  Future<Map<String, dynamic>> _loadOpenCheck(
    String checkId,
    String actorAccountId,
  ) async {
    final row = await _loadCheck(checkId);
    if (row['penggarap_akun_id'] != actorAccountId &&
        row['pemilik_akun_id'] != actorAccountId) {
      throw StateError('Titik dijawab penggarap atau pemilik kebun.');
    }
    if (row['waktu'] != null || row['alasan'] != null) {
      throw StateError('Titik ini sudah dijawab.');
    }
    return row;
  }

  Future<void> _insertCheck(
    SqliteWriteContext tx, {
    required Map<String, dynamic> row,
    required String type,
    required String message,
    required String actorAccountId,
    required String deviceCode,
    required String nowIso,
  }) => tx.execute(
    '''
    INSERT INTO pemeriksaan (
      id, dibuat_pada, dibuat_oleh, kode_hp,
      lahan_id, garapan_id, cek_titik_id, jenis, pesan
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ''',
    [
      _idGenerator.nextId(),
      nowIso,
      actorAccountId,
      deviceCode,
      row['lahan_id'],
      row['garapan_id'],
      row['id'],
      type,
      message,
    ],
  );
}

final plotPointRepositoryProvider = Provider<PlotPointRepository>((ref) {
  return PlotPointRepository(
    db: ref.watch(databaseProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});
