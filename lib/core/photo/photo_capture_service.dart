import 'dart:io';

import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Uploads locally queued photos to Supabase Storage (`bukti` bucket) (`ENH-05`).
class SupabasePhotoUploader implements PhotoUploader {
  final SupabaseClient _client;
  final String bucketName;

  const SupabasePhotoUploader(this._client, {this.bucketName = 'bukti'});

  @override
  Future<void> upload({
    required String localPath,
    required String serverPath,
  }) async {
    final file = File(localPath);
    if (!await file.exists()) {
      throw FileSystemException('File foto lokal tidak ditemukan', localPath);
    }
    final bytes = await file.readAsBytes();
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
        serverConfig.hasServerEndpoints && !serverConfig.useLocalDemoAccount
        ? SupabasePhotoUploader(Supabase.instance.client)
        : const NoopPhotoUploader();
    return PhotoQueueService(
      db: db,
      compressor: const PassThroughPhotoCompressor(),
      uploader: uploader,
      clock: ref.watch(clockProvider),
      idGenerator: ref.watch(idGeneratorProvider),
      resolvePhotoDirectory: () async {
        final dir = await getApplicationSupportDirectory();
        return p.join(dir.path, 'photos');
      },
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
