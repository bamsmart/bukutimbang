import 'dart:async';
import 'dart:io';

import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Private Supabase Storage bucket storing all evidence photos across both modes
/// (matches `halaman-pemilik`, `pembenaran-nota-luar`, and `daftar-konfigurasi.md`).
const String kEvidencePhotoBucket = 'foto-bukti';

/// Folder that keeps evidence photos until they are uploaded.
Future<String> evidencePhotoDirectory() async {
  final dir = await getApplicationSupportDirectory();
  return p.join(dir.path, 'photos');
}

/// Uploads locally queued photos to Supabase Storage (`foto-bukti` bucket) (`ENH-05`).
class SupabasePhotoUploader implements PhotoUploader {
  final SupabaseClient _client;
  final String bucketName;
  final String Function()? _deviceCodeProvider;

  const SupabasePhotoUploader(
    this._client, {
    this.bucketName = kEvidencePhotoBucket,
    String Function()? deviceCodeProvider,
  }) : _deviceCodeProvider = deviceCodeProvider;

  void _attachDeviceHeader() {
    final code = _deviceCodeProvider?.call().trim();
    if (code != null && code.isNotEmpty) {
      if (_client.headers['x-kode-hp'] != code) {
        _client.headers = {..._client.headers, 'x-kode-hp': code};
      }
    }
  }

  @override
  Future<void> upload({
    required String localPath,
    required String serverPath,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Unggah berkas lokal tidak didukung di web');
    }
    final file = File(localPath);
    if (!await file.exists()) {
      throw FileSystemException('File foto lokal tidak ditemukan', localPath);
    }
    final bytes = await file.readAsBytes();
    _attachDeviceHeader();
    await _client.storage.from(bucketName).uploadBinary(
      serverPath,
      bytes,
      fileOptions: const FileOptions(
        contentType: 'image/jpeg',
        upsert: true,
      ),
    );
  }
}

class NoopPhotoUploader implements PhotoUploader {
  const NoopPhotoUploader();

  @override
  Future<void> upload({
    required String localPath,
    required String serverPath,
  }) async {}
}

/// Coordinates background photo queue draining with concurrency control and
/// exponential retry backoff when uploads fail offline.
class PhotoSyncRunner {
  final PhotoQueueService _queueService;
  final Duration _initialRetryDelay;

  bool _disposed = false;
  bool _running = false;
  bool _needsAnotherPass = false;
  int _consecutiveFailures = 0;
  Timer? _retryTimer;

  PhotoSyncRunner({
    required PhotoQueueService queueService,
    Duration initialRetryDelay = const Duration(seconds: 15),
  }) : _queueService = queueService,
       _initialRetryDelay = initialRetryDelay;

  Future<int> triggerUpload() async {
    if (_disposed) return 0;
    if (_running) {
      _needsAnotherPass = true;
      return 0;
    }
    _retryTimer?.cancel();
    _retryTimer = null;
    _running = true;

    var totalUploaded = 0;
    try {
      do {
        _needsAnotherPass = false;
        final pendingBefore = await _queueService.listPending();
        if (pendingBefore.isEmpty) {
          _consecutiveFailures = 0;
          break;
        }
        final uploaded = await _queueService.processPending();
        totalUploaded += uploaded;

        final remaining = await _queueService.listPending();
        if (remaining.isEmpty) {
          _consecutiveFailures = 0;
        } else if (uploaded == 0) {
          _consecutiveFailures++;
          _scheduleRetry();
          break;
        }
      } while (_needsAnotherPass && !_disposed);
    } finally {
      _running = false;
    }
    return totalUploaded;
  }

  void _scheduleRetry() {
    if (_disposed) return;
    _retryTimer?.cancel();
    final shift = (_consecutiveFailures - 1).clamp(0, 7);
    final rawSeconds = _initialRetryDelay.inSeconds << shift;
    final cappedSeconds = rawSeconds > 30 * 60 ? 30 * 60 : rawSeconds;
    _retryTimer = Timer(Duration(seconds: cappedSeconds), () {
      if (!_disposed) {
        unawaited(triggerUpload());
      }
    });
  }

  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _retryTimer = null;
  }
}

/// Real camera/gallery photo capture service backed by `image_picker` and
/// [PhotoQueueService] (`ENH-05`).
///
/// Captures or picks a compressed JPEG, persists it to local app storage, and
/// enqueues it into `antrean_foto` for background upload when online.
class PhotoCaptureService {
  final ImagePicker _picker;
  final PhotoQueueService? _queueService;

  PhotoCaptureService({
    ImagePicker? picker,
    PhotoQueueService? queueService,
  }) : _picker = picker ?? ImagePicker(),
       _queueService = queueService;

  /// Captures a photo from camera (or picks from gallery) and enqueues it in
  /// `antrean_foto` when local SQLite is available. Returns the persisted local
  /// file path or `null` if the user cancelled.
  Future<String?> captureAndQueue({
    required String table,
    required String rowId,
    bool fromCamera = true,
    bool aggressiveShrink = false,
  }) async {
    final picked = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: aggressiveShrink ? 1024 : 1600,
      maxHeight: aggressiveShrink ? 1024 : 1600,
      imageQuality: aggressiveShrink ? 65 : 78,
    );
    if (picked == null) return null;

    final queue = _queueService;
    if (queue != null) {
      final bytes = await picked.readAsBytes();
      final queued = await queue.enqueue(
        table: table,
        rowId: rowId,
        rawBytes: bytes,
        aggressiveShrink: aggressiveShrink,
      );
      return queued.localPath;
    }
    return picked.path;
  }
}

final photoQueueServiceProvider = Provider<PhotoQueueService?>((ref) {
  final serverConfig = ref.watch(serverConfigProvider);
  final session = ref.watch(sessionControllerProvider);
  try {
    final db = ref.watch(databaseProvider);
    final uploader =
        serverConfig.hasSupabaseConfig && !serverConfig.useLocalDemoAccount
        ? SupabasePhotoUploader(
            Supabase.instance.client,
            deviceCodeProvider: () =>
                ref.read(sessionControllerProvider)?.deviceCode ??
                session?.deviceCode ??
                '',
          )
        : const NoopPhotoUploader();
    return PhotoQueueService(
      db: db,
      compressor: const PassThroughPhotoCompressor(),
      uploader: uploader,
      clock: ref.watch(clockProvider),
      idGenerator: ref.watch(idGeneratorProvider),
      resolvePhotoDirectory: evidencePhotoDirectory,
      currentAccountId: () => session?.accountId ?? '',
      currentDeviceCode: () => session?.deviceCode ?? '',
    );
  } catch (_) {
    return null;
  }
});

final photoCaptureServiceProvider = Provider<PhotoCaptureService>((ref) {
  return PhotoCaptureService(
    queueService: ref.watch(photoQueueServiceProvider),
  );
});

/// Watches `antrean_foto` and automatically uploads pending evidence photos to
/// Supabase Storage (`foto-bukti`) whenever a real server session is active.
final photoSyncLifecycleProvider = Provider<void>((ref) {
  final serverConfig = ref.watch(serverConfigProvider);
  final session = ref.watch(sessionControllerProvider);
  if (!serverConfig.hasSupabaseConfig ||
      serverConfig.useLocalDemoAccount ||
      session == null ||
      session.isDeviceRevoked) {
    return;
  }

  final queueService = ref.watch(photoQueueServiceProvider);
  if (queueService == null) return;

  final PowerSyncDatabase db;
  try {
    db = ref.watch(databaseProvider);
  } catch (_) {
    return;
  }

  final runner = PhotoSyncRunner(queueService: queueService);
  var disposed = false;

  final sub = db
      .watch(
        'SELECT COUNT(*) AS total FROM antrean_foto WHERE terkirim_pada IS NULL',
      )
      .listen(
        (rows) {
          if (disposed) return;
          final total = rows.isNotEmpty
              ? ((rows.first['total'] as int?) ?? 0)
              : 0;
          if (total > 0) {
            unawaited(runner.triggerUpload());
          }
        },
        onError: (_) {},
      );

  unawaited(runner.triggerUpload());

  ref.onDispose(() {
    disposed = true;
    runner.dispose();
    sub.cancel();
  });
});
