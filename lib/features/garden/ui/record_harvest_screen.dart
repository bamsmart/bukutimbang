import 'dart:io';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_cards.dart';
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
  String? _scalePhotoPath;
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

  Future<void> _captureScalePhoto() async {
    final captured = await pickPhotoOrExplain(
      context,
      ref.read(harvestCameraCaptureProvider).captureFromCamera,
    );
    if (!mounted || captured == null) return;
    setState(() => _scalePhotoPath = captured.localPath);
  }

  Future<void> _save() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _saving) return;
    final l10n = AppLocalizations.of(context)!;

    final rawWeight = _weightController.text.trim();
    final fieldWeightGram = rawWeight.isEmpty ? null : parseKgToGram(rawWeight);
    if (rawWeight.isNotEmpty && fieldWeightGram == null) {
      setState(() => _errorText = l10n.gardenWeightUnreadableError);
      return;
    }
    final rawUnits = _unitCountController.text.trim();
    final unitCount = rawUnits.isEmpty ? null : int.tryParse(rawUnits);
    if (rawUnits.isNotEmpty && (unitCount == null || unitCount < 0)) {
      setState(() => _errorText = l10n.gardenUnitsUnreadableError);
      return;
    }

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
        scalePhotoPath: fieldWeightGram == null ? null : _scalePhotoPath,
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

  void _setWithoutPhoto(bool value) => setState(() {
    _withoutPhoto = value;
    _errorText = null;
  });

  void _setState(HarvestState value) => setState(() {
    _state = value;
    _errorText = null;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final plot = widget.args.tenancy.plot;
    final isLost = _state == HarvestState.hilang;
    final hasPhoto = _photoPath != null && !_withoutPhoto;
    final needsPhoto = !hasPhoto && !_withoutPhoto && !isLost;

    final (title, hint) = switch ((isLost, needsPhoto)) {
      (true, _) => (l10n.gardenHarvestLostTitle, l10n.gardenHarvestLostHint),
      (_, true) => (
        l10n.gardenHarvestPhotoTitle,
        plot.commodity == PlotCommodity.rubber
            ? l10n.gardenRubberCloseUpHint
            : null,
      ),
      _ => (
        hasPhoto ? l10n.gardenHarvestReadyTitle : l10n.gardenNoPhotoReasonLabel,
        null,
      ),
    };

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
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(title, style: AppTheme.questionTitleStyle),
                    if (hint != null) ...[
                      const SizedBox(height: 4),
                      Text(hint, style: theme.textTheme.bodyLarge),
                    ],
                    const SizedBox(height: AppTheme.screenPadding),
                    if (hasPhoto) ..._photoSection(l10n),
                    if (needsPhoto) const _CameraPlaceholder(),
                    if (_withoutPhoto && !isLost)
                      TextField(
                        key: const Key('harvest_no_photo_reason_field'),
                        controller: _noPhotoReasonController,
                        decoration: InputDecoration(
                          labelText: l10n.gardenNoPhotoReasonLabel,
                        ),
                      ),
                    if (isLost) ..._lostFields(l10n, hasPhoto),
                    if (!needsPhoto && !isLost) ...[
                      const SizedBox(height: AppTheme.cardGap),
                      _optionalFields(l10n),
                    ],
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: needsPhoto
                    ? _photoActions(l10n)
                    : _saveActions(l10n, isLost: isLost),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _photoActions(AppLocalizations l10n) => [
    FilledButton.icon(
      key: const Key('harvest_capture_photo_button'),
      onPressed: _capturePhoto,
      icon: const Icon(Icons.photo_camera_outlined),
      label: Text(l10n.gardenCapturePhotoButton),
    ),
    const SizedBox(height: 8),
    Text(
      l10n.gardenHarvestPhotoTimeHint,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyMedium,
    ),
    TextButton(
      key: const Key('harvest_no_photo_switch'),
      onPressed: () => _setWithoutPhoto(true),
      child: Text(l10n.gardenNoPhotoToggle),
    ),
    TextButton(
      key: const Key('harvest_lost_button'),
      onPressed: () => _setState(HarvestState.hilang),
      child: Text(l10n.gardenHarvestLostButton),
    ),
  ];

  List<Widget> _saveActions(AppLocalizations l10n, {required bool isLost}) => [
    FilledButton(
      key: const Key('harvest_save_button'),
      onPressed: _saving ? null : _save,
      child: Text(l10n.gardenHarvestSaveButton),
    ),
    if (_withoutPhoto || isLost)
      TextButton(
        key: const Key('harvest_back_to_photo_button'),
        onPressed: _saving
            ? null
            : () {
                _setWithoutPhoto(false);
                _setState(HarvestState.diKebun);
              },
        child: Text(l10n.gardenHarvestUseCameraButton),
      ),
  ];

  List<Widget> _photoSection(AppLocalizations l10n) => [
    ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: Image.file(
        File(_photoPath!),
        height: 220,
        fit: BoxFit.cover,
        cacheWidth: 900,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Chip(
          key: const Key('harvest_photo_attached_badge'),
          avatar: const Icon(Icons.check, size: 18),
          label: Text(l10n.photoAttachedLabel),
        ),
        if (_location != null && !_location!.isAvailable)
          Chip(
            key: const Key('harvest_location_unavailable_badge'),
            avatar: const Icon(Icons.location_off_outlined, size: 18),
            label: Text(l10n.gardenLocationUnavailableBadge),
          ),
        if (_location?.isMockLocation ?? false)
          Chip(
            key: const Key('harvest_mock_location_badge'),
            avatar: const Icon(Icons.warning_amber_rounded, size: 18),
            label: Text(l10n.gardenMockLocationBadge),
          ),
        TextButton.icon(
          key: const Key('harvest_retake_photo_button'),
          onPressed: _saving ? null : _capturePhoto,
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(l10n.gardenPhotoRetakeButton),
        ),
      ],
    ),
  ];

  Widget _weightField(AppLocalizations l10n) => TextField(
    key: const Key('harvest_weight_field'),
    controller: _weightController,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(labelText: l10n.gardenFieldWeightLabel),
  );

  Widget _scalePhotoOffer(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const Key('harvest_scale_photo_button'),
          onPressed: _saving ? null : _captureScalePhoto,
          icon: Icon(
            _scalePhotoPath == null
                ? Icons.photo_camera_outlined
                : Icons.check,
          ),
          label: Text(
            _scalePhotoPath == null
                ? l10n.gardenScalePhotoButton
                : l10n.gardenScalePhotoAttached,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.gardenScalePhotoHint,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );

  Widget _noteField(String label) => TextField(
    key: const Key('harvest_note_field'),
    controller: _noteController,
    maxLines: 2,
    decoration: InputDecoration(labelText: label),
  );

  List<Widget> _lostFields(AppLocalizations l10n, bool hasPhoto) => [
    if (!hasPhoto)
      OutlinedButton.icon(
        key: const Key('harvest_capture_photo_button'),
        onPressed: _saving ? null : _capturePhoto,
        icon: const Icon(Icons.photo_camera_outlined),
        label: Text(l10n.gardenCapturePhotoButton),
      ),
    const SizedBox(height: AppTheme.cardGap),
    _noteField(l10n.gardenLostCarrierLabel),
    const SizedBox(height: AppTheme.cardGap),
    _weightField(l10n),
  ];

  Widget _optionalFields(AppLocalizations l10n) => AppSurfaceCard(
    padding: EdgeInsets.zero,
    child: ExpansionTile(
      key: const Key('harvest_more_section'),
      maintainState: true,
      shape: const Border(),
      title: Text(l10n.gardenHarvestMoreTitle),
      subtitle: Text(l10n.gardenOptionalHint),
      childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        _weightField(l10n),
        ListenableBuilder(
          listenable: _weightController,
          builder: (context, _) => _weightController.text.trim().isEmpty
              ? const SizedBox.shrink()
              : _scalePhotoOffer(l10n),
        ),
        const SizedBox(height: AppTheme.cardGap),
        TextField(
          key: const Key('harvest_unit_count_field'),
          controller: _unitCountController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: l10n.gardenUnitCountLabel),
        ),
        SwitchListTile(
          key: const Key('harvest_held_switch'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.gardenHarvestHeldToggle),
          value: _state == HarvestState.ditahan,
          onChanged: (held) =>
              _setState(held ? HarvestState.ditahan : HarvestState.diKebun),
        ),
        _noteField(l10n.gardenHarvestNoteLabel),
      ],
    ),
  );
}

class _CameraPlaceholder extends StatelessWidget {
  const _CameraPlaceholder();

  @override
  Widget build(BuildContext context) => Container(
    height: 200,
    decoration: BoxDecoration(
      color: AppTheme.lightGreenSurfaceColor,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
    ),
    child: const Icon(
      Icons.photo_camera_outlined,
      size: 64,
      color: AppTheme.primaryColor,
    ),
  );
}
