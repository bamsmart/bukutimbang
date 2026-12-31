import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Camera-only harvest capture abstraction (NEVER opens gallery per UC-17 rule).
class CapturedHarvestPhoto {
  final String localPath;
  final bool isBlurry;

  const CapturedHarvestPhoto({
    required this.localPath,
    this.isBlurry = false,
  });
}

abstract class HarvestCameraCapture {
  Future<CapturedHarvestPhoto?> captureFromCamera();
}

class _DeviceHarvestCamera implements HarvestCameraCapture {
  final EvidencePhotoPicker _picker;

  const _DeviceHarvestCamera(this._picker);

  @override
  Future<CapturedHarvestPhoto?> captureFromCamera() async {
    final photo = await _picker.pick(fromCamera: true);
    return photo == null
        ? null
        : CapturedHarvestPhoto(localPath: photo.localPath);
  }
}

final harvestCameraCaptureProvider = Provider<HarvestCameraCapture>(
  (ref) => _DeviceHarvestCamera(ref.watch(evidencePhotoPickerProvider)),
);

/// One-shot location reading taken only at photo capture time (`UC-17-T2`).
/// Never polls in background.
class OneShotLocationReading {
  final double? lat;
  final double? lng;
  final double? accuracyMeters;
  final bool isMockLocation;
  final bool permissionDenied;

  const OneShotLocationReading({
    this.lat,
    this.lng,
    this.accuracyMeters,
    this.isMockLocation = false,
    this.permissionDenied = false,
  });

  bool get isAvailable => !permissionDenied && lat != null && lng != null;
}

abstract class OneShotLocationProvider {
  Future<OneShotLocationReading> readOnce();
}

class _UnavailableLocationProvider implements OneShotLocationProvider {
  const _UnavailableLocationProvider();

  @override
  Future<OneShotLocationReading> readOnce() async =>
      const OneShotLocationReading(permissionDenied: true);
}

final oneShotLocationProvider = Provider<OneShotLocationProvider>(
  (_) => const _UnavailableLocationProvider(),
);

/// Arguments for [RecordHarvestScreen].
class RecordHarvestArgs {
  final WorkerTenancyOverview tenancy;
  final String? overrideEventTimeIso;

  const RecordHarvestArgs({
    required this.tenancy,
    this.overrideEventTimeIso,
  });
}

/// Harvest recording screen (`UC-17-T2`, `T8`, `T9`, K1, K8).
class RecordHarvestScreen extends ConsumerStatefulWidget {
  final RecordHarvestArgs args;

  const RecordHarvestScreen({
    super.key,
    required this.args,
  });

  @override
  ConsumerState<RecordHarvestScreen> createState() =>
      _RecordHarvestScreenState();
}

class _RecordHarvestScreenState extends ConsumerState<RecordHarvestScreen> {
  final _weightController = TextEditingController();
  final _unitCountController = TextEditingController();
  final _noPhotoReasonController = TextEditingController();
  final _noteController = TextEditingController();

  String? _photoPath;
  bool _photoBlurry = false;
  bool _withoutPhoto = false;
  OneShotLocationReading? _location;
  HarvestState _state = HarvestState.diKebun;
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _weightController.dispose();
    _unitCountController.dispose();
    _noPhotoReasonController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _capturePhoto() async {
    final l10n = AppLocalizations.of(context)!;
    final captured = await pickPhotoOrExplain(
      context,
      ref.read(harvestCameraCaptureProvider).captureFromCamera,
    );
    if (!mounted) return;
    if (captured == null) return;

    var keepBlurry = false;
    if (captured.isBlurry) {
      final keep = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.gardenHarvestScreenTitle),
          content: Text(l10n.gardenPhotoBlurryWarning),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.gardenPhotoRetakeButton),
            ),
            FilledButton(
              key: const Key('harvest_keep_blurry_button'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.gardenPhotoKeepBlurryButton),
            ),
          ],
        ),
      );
      if (keep != true) return;
      keepBlurry = true;
    }

    final loc = await ref.read(oneShotLocationProvider).readOnce();
    if (!mounted) return;
    setState(() {
      _photoPath = captured.localPath;
      _photoBlurry = keepBlurry;
      _withoutPhoto = false;
      _location = loc;
      _errorText = null;
    });
  }

  Future<void> _save() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _saving) return;
    final l10n = AppLocalizations.of(context)!;

    final rawWeight = _weightController.text.trim();
    int? fieldWeightGram;
    if (rawWeight.isNotEmpty) {
      fieldWeightGram = parseKgToGram(rawWeight);
    }
    final rawUnits = _unitCountController.text.trim();
    final unitCount = rawUnits.isEmpty ? null : int.tryParse(rawUnits);

    final effectivePhoto = _withoutPhoto ? null : _photoPath;
    final validation = validateHarvestInput(
      photoPath: effectivePhoto,
      state: _state,
      lateReason: _noPhotoReasonController.text,
      note: _noteController.text,
      fieldWeightGram: fieldWeightGram,
      unitCount: unitCount,
    );
    if (!validation.isValid) {
      setState(() {
        _errorText = validation.errorCode == 'lost_requires_evidence'
            ? l10n.gardenLostRequiresEvidence
            : l10n.gardenNoPhotoReasonRequired;
      });
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final nowIso = widget.args.overrideEventTimeIso ??
          ref.read(clockProvider).nowIsoUtc();
      final record = await ref.read(gardenRepositoryProvider).recordHarvest(
        plotId: widget.args.tenancy.plot.id,
        tenancyId: widget.args.tenancy.tenancy.id,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
        timeIso: nowIso,
        photoPath: effectivePhoto,
        fieldWeightGram: fieldWeightGram,
        unitCount: unitCount,
        lat: _location?.isAvailable == true ? _location!.lat : null,
        lng: _location?.isAvailable == true ? _location!.lng : null,
        isMockLocation: _location?.isMockLocation ?? false,
        state: _state,
        lateReason: _withoutPhoto ? _noPhotoReasonController.text.trim() : null,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        isPhotoBlurry: _photoBlurry,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.gardenHarvestSaved)),
      );
      Navigator.of(context).pop(record);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final plot = widget.args.tenancy.plot;

    return Scaffold(
      key: const Key('record_harvest_screen'),
      appBar: AppBar(title: Text(l10n.gardenHarvestScreenTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Plot name always large at top (`UC-17`).
                    Text(
                      plot.name,
                      key: const Key('harvest_plot_name_header'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (plot.commodity == PlotCommodity.rubber) ...[
                      const SizedBox(height: 6),
                      Text(
                        l10n.gardenRubberCloseUpHint,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTheme.cardGap),

                    FilledButton.icon(
                      key: const Key('harvest_capture_photo_button'),
                      onPressed: _saving ? null : _capturePhoto,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(l10n.gardenCapturePhotoButton),
                    ),
                    const SizedBox(height: 8),

                    if (_photoPath != null && !_withoutPhoto) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(
                          key: const Key('harvest_photo_attached_badge'),
                          avatar: const Icon(Icons.check, size: 18),
                          label: Text(l10n.photoAttachedLabel),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    if (_location != null) ...[
                      Wrap(
                        spacing: 8,
                        children: [
                          if (!_location!.isAvailable)
                            Chip(
                              key: const Key('harvest_location_unavailable_badge'),
                              avatar: const Icon(Icons.location_off_outlined, size: 18),
                              label: Text(l10n.gardenLocationUnavailableBadge),
                            ),
                          if (_location!.isMockLocation)
                            Chip(
                              key: const Key('harvest_mock_location_badge'),
                              avatar: const Icon(Icons.warning_amber_rounded, size: 18),
                              label: Text(l10n.gardenMockLocationBadge),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],

                    SwitchListTile(
                      key: const Key('harvest_no_photo_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.gardenNoPhotoToggle),
                      value: _withoutPhoto,
                      onChanged: (v) => setState(() {
                        _withoutPhoto = v;
                        _errorText = null;
                      }),
                    ),

                    if (_withoutPhoto) ...[
                      TextField(
                        key: const Key('harvest_no_photo_reason_field'),
                        controller: _noPhotoReasonController,
                        decoration: InputDecoration(
                          labelText: l10n.gardenNoPhotoReasonLabel,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],

                    TextField(
                      key: const Key('harvest_weight_field'),
                      controller: _weightController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.gardenFieldWeightLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    TextField(
                      key: const Key('harvest_unit_count_field'),
                      controller: _unitCountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.gardenUnitCountLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    Text(
                      l10n.gardenHarvestStateLabel,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<HarvestState>(
                      key: const Key('harvest_state_selector'),
                      segments: [
                        ButtonSegment(
                          value: HarvestState.diKebun,
                          label: Text(l10n.gardenStateAtPlot),
                        ),
                        ButtonSegment(
                          value: HarvestState.ditahan,
                          label: Text(l10n.gardenStateHeld),
                        ),
                        ButtonSegment(
                          value: HarvestState.hilang,
                          label: Text(l10n.gardenStateLost),
                        ),
                      ],
                      selected: {_state},
                      onSelectionChanged: (s) => setState(() {
                        _state = s.first;
                        _errorText = null;
                      }),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    TextField(
                      key: const Key('harvest_note_field'),
                      controller: _noteController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: _state == HarvestState.hilang
                            ? l10n.gardenLostCarrierLabel
                            : l10n.gardenHarvestNoteLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),

                    if (_errorText != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _errorText!,
                        key: const Key('harvest_error_text'),
                        style: const TextStyle(
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: FilledButton(
                key: const Key('harvest_save_button'),
                onPressed: _saving ? null : _save,
                child: Text(l10n.gardenHarvestSaveButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
