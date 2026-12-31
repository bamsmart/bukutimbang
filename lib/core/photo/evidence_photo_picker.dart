import 'dart:io';
import 'dart:typed_data';

import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

/// A photo kept in app storage, waiting for its record to be saved.
class TakenPhoto {
  final String localPath;
  final Uint8List bytes;

  const TakenPhoto({required this.localPath, required this.bytes});
}

/// Takes one evidence photo for a record that does not exist yet.
///
/// Unlike [PhotoCaptureService], this never writes `antrean_foto`: the
/// repository queues the upload together with the record, so an abandoned form
/// uploads nothing.
abstract interface class EvidencePhotoPicker {
  /// Returns null when the user cancels.
  Future<TakenPhoto?> pick({required bool fromCamera});
}

class DeviceEvidencePhotoPicker implements EvidencePhotoPicker {
  final ImagePicker _picker;
  final IdGenerator _idGenerator;
  final Future<String> Function() _resolvePhotoDirectory;

  DeviceEvidencePhotoPicker({
    ImagePicker? picker,
    required IdGenerator idGenerator,
    Future<String> Function() resolvePhotoDirectory = evidencePhotoDirectory,
  }) : _picker = picker ?? ImagePicker(),
       _idGenerator = idGenerator,
       _resolvePhotoDirectory = resolvePhotoDirectory;

  @override
  Future<TakenPhoto?> pick({required bool fromCamera}) async {
    final picked = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 78,
    );
    if (picked == null) return null;

    // The picker returns a cache file that Android may delete before the photo
    // is uploaded, so keep a copy in app storage.
    final bytes = await picked.readAsBytes();
    final file = File(
      p.join(await _resolvePhotoDirectory(), '${_idGenerator.nextId()}.jpg'),
    );
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return TakenPhoto(localPath: file.path, bytes: bytes);
  }
}

final evidencePhotoPickerProvider = Provider<EvidencePhotoPicker>(
  (ref) => DeviceEvidencePhotoPicker(
    idGenerator: ref.watch(idGeneratorProvider),
  ),
);

/// Runs [pick] and tells the user when the camera or gallery cannot be used.
Future<T?> pickPhotoOrExplain<T>(
  BuildContext context,
  Future<T?> Function() pick,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = AppLocalizations.of(context)!.photoCaptureFailedMessage;
  try {
    return await pick();
  } on Exception {
    messenger.showSnackBar(SnackBar(content: Text(message)));
    return null;
  }
}
