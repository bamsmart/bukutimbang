import 'dart:io';

import 'package:bukutimbang/core/config/server_config.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns a stored evidence path into something that can be shown: a file still
/// on this phone, or a short-lived link to the private bucket. Returns null
/// while the photo is only on the sender's phone.
typedef EvidencePhotoResolver = Future<ImageProvider?> Function(String path);

final evidencePhotoResolverProvider = Provider<EvidencePhotoResolver>((ref) {
  final config = ref.watch(serverConfigProvider);
  final deviceCode = ref.watch(sessionControllerProvider)?.deviceCode ?? '';
  return (path) async {
    if (path.startsWith('/')) {
      if (kIsWeb) return null;
      final file = File(path);
      return await file.exists() ? FileImage(file) : null;
    }
    if (!config.hasSupabaseConfig || config.useLocalDemoAccount) return null;
    final client = Supabase.instance.client;
    // Row and photo policies only answer to a registered phone.
    if (client.headers['x-kode-hp'] != deviceCode) {
      client.headers = {...client.headers, 'x-kode-hp': deviceCode};
    }
    final url = await client.storage
        .from(kEvidencePhotoBucket)
        .createSignedUrl(path, 3600);
    return NetworkImage(url);
  };
});

/// Shows one evidence photo, large enough to read, with a tap to zoom.
class EvidencePhoto extends ConsumerStatefulWidget {
  final String path;
  final String label;

  const EvidencePhoto({super.key, required this.path, required this.label});

  @override
  ConsumerState<EvidencePhoto> createState() => _EvidencePhotoState();
}

class _EvidencePhotoState extends ConsumerState<EvidencePhoto> {
  late Future<ImageProvider?> _image = _resolve();

  Future<ImageProvider?> _resolve() =>
      ref.read(evidencePhotoResolverProvider)(widget.path);

  @override
  void didUpdateWidget(EvidencePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) _image = _resolve();
  }

  Widget _unavailable(String message) => Container(
    constraints: const BoxConstraints(minHeight: 96),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(16),
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Text(message, textAlign: TextAlign.center),
  );

  void _zoom(ImageProvider image) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(title: Text(widget.label)),
          body: InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image(image: image)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: FutureBuilder<ImageProvider?>(
        future: _image,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _unavailable(l10n.evidencePhotoNeedsSignal);
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return _unavailable(l10n.evidencePhotoLoading);
          }
          final image = snapshot.data;
          if (image == null) return _unavailable(l10n.evidencePhotoNotSent);
          return Semantics(
            button: true,
            label: widget.label,
            child: InkWell(
              onTap: () => _zoom(image),
              child: Image(
                image: image,
                height: 260,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    _unavailable(l10n.evidencePhotoNeedsSignal),
              ),
            ),
          );
        },
      ),
    );
  }
}
