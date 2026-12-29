import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

/// Represents a row in the device-only `antrean_foto` table.
class QueuedPhoto {
  final String id;
  final String table;
  final String rowId;
  final String localPath;
  final String serverPath;
  final int attempts;
  final String? uploadedAt;

  const QueuedPhoto({
    required this.id,
    required this.table,
    required this.rowId,
    required this.localPath,
    required this.serverPath,
    required this.attempts,
    this.uploadedAt,
  });

  bool get isUploaded => uploadedAt != null && uploadedAt!.isNotEmpty;
}

/// Compresses raw photo bytes before writing `<id>.jpg` locally.
abstract interface class PhotoCompressor {
  Future<Uint8List> compress(
    Uint8List rawBytes, {
    required bool aggressiveShrink,
  });
}

/// Default pass-through compressor for tests or already-compressed JPEGs.
class PassThroughPhotoCompressor implements PhotoCompressor {
  const PassThroughPhotoCompressor();

  @override
  Future<Uint8List> compress(
    Uint8List rawBytes, {
    required bool aggressiveShrink,
  }) async {
    return rawBytes;
  }
}

/// Uploads a local photo file to Supabase Storage.
abstract interface class PhotoUploader {
  Future<void> upload({
    required String localPath,
    required String serverPath,
  });
}

/// Persists compressed photos locally as `<id>.jpg`, records them in
/// `antrean_foto`, and uploads them after the app restarts or reconnects.
class PhotoQueueService {
  final PowerSyncDatabase _db;
  final PhotoCompressor _compressor;
  final PhotoUploader _uploader;
  final Clock _clock;
  final IdGenerator _idGenerator;
  final Future<String> Function() _resolvePhotoDirectory;
  final String Function() _currentAccountId;
  final String Function() _currentDeviceCode;

  PhotoQueueService({
    required PowerSyncDatabase db,
    required PhotoCompressor compressor,
    required PhotoUploader uploader,
    required Clock clock,
    required IdGenerator idGenerator,
    required Future<String> Function() resolvePhotoDirectory,
    required String Function() currentAccountId,
    required String Function() currentDeviceCode,
  }) : _db = db,
       _compressor = compressor,
       _uploader = uploader,
       _clock = clock,
       _idGenerator = idGenerator,
       _resolvePhotoDirectory = resolvePhotoDirectory,
       _currentAccountId = currentAccountId,
       _currentDeviceCode = currentDeviceCode;

  /// Compresses and saves the photo to `<photoDir>/<id>.jpg`, inserts an
  /// `antrean_foto` row, and returns the `serverPath` to store in `foto_path`
  /// immediately at capture time.
  Future<QueuedPhoto> enqueue({
    required String table,
    required String rowId,
    required Uint8List rawBytes,
    bool aggressiveShrink = false,
  }) async {
    final id = _idGenerator.nextId();
    final fileName = '$id.jpg';
    final dirPath = await _resolvePhotoDirectory();
    final localPath = p.join(dirPath, fileName);
    final serverPath = '$table/$fileName';

    final compressed = await _compressor.compress(
      rawBytes,
      aggressiveShrink: aggressiveShrink,
    );

    final file = File(localPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(compressed, flush: true);

    final now = _clock.nowIsoUtc();
    await _db.execute(
      '''
      INSERT INTO antrean_foto (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, NULL)
      ''',
      [
        id,
        now,
        _currentAccountId(),
        _currentDeviceCode(),
        table,
        rowId,
        localPath,
        serverPath,
      ],
    );

    return QueuedPhoto(
      id: id,
      table: table,
      rowId: rowId,
      localPath: localPath,
      serverPath: serverPath,
      attempts: 0,
    );
  }

  /// Lists all photos waiting to be uploaded.
  Future<List<QueuedPhoto>> listPending() async {
    final rows = await _db.getAll(
      '''
      SELECT id, tabel, baris_id, path_hp, path_server, percobaan, terkirim_pada
      FROM antrean_foto
      WHERE terkirim_pada IS NULL
      ORDER BY dibuat_pada ASC
      ''',
    );
    return rows.map(_fromRow).toList(growable: false);
  }

  /// Attempts to upload all pending photos sequentially.
  ///
  /// Failed uploads increment `percobaan` and remain in `antrean_foto` so they
  /// automatically resume on the next run or after app restart.
  Future<int> processPending() async {
    final pending = await listPending();
    var uploadedCount = 0;

    for (final item in pending) {
      try {
        await _uploader.upload(
          localPath: item.localPath,
          serverPath: item.serverPath,
        );
        await _db.execute(
          '''
          UPDATE antrean_foto
          SET percobaan = percobaan + 1, terkirim_pada = ?
          WHERE id = ?
          ''',
          [_clock.nowIsoUtc(), item.id],
        );
        uploadedCount++;
      } on Object {
        await _db.execute(
          'UPDATE antrean_foto SET percobaan = percobaan + 1 WHERE id = ?',
          [item.id],
        );
      }
    }

    return uploadedCount;
  }

  QueuedPhoto _fromRow(Map<String, dynamic> row) {
    return QueuedPhoto(
      id: row['id'] as String,
      table: row['tabel'] as String,
      rowId: row['baris_id'] as String,
      localPath: row['path_hp'] as String,
      serverPath: row['path_server'] as String,
      attempts: (row['percobaan'] as int?) ?? 0,
      uploadedAt: row['terkirim_pada'] as String?,
    );
  }
}
