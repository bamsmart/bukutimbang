import 'dart:typed_data';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_cards.dart';
import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/money/rupiah_input.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Photo picked for an external receipt (camera OR gallery allowed per UC-17).
class PickedSalePhoto {
  final String localPath;
  final ReceiptPhotoSource source;
  final Uint8List bytes;

  const PickedSalePhoto({
    required this.localPath,
    required this.source,
    required this.bytes,
  });
}

abstract class SalePhotoPicker {
  Future<PickedSalePhoto?> pickPhoto(ReceiptPhotoSource source);
}

class _DeviceSalePhotoPicker implements SalePhotoPicker {
  final EvidencePhotoPicker _picker;

  const _DeviceSalePhotoPicker(this._picker);

  @override
  Future<PickedSalePhoto?> pickPhoto(ReceiptPhotoSource source) async {
    final photo = await _picker.pick(
      fromCamera: source == ReceiptPhotoSource.camera,
    );
    return photo == null
        ? null
        : PickedSalePhoto(
            localPath: photo.localPath,
            source: source,
            bytes: photo.bytes,
          );
  }
}

final salePhotoPickerProvider = Provider<SalePhotoPicker>(
  (ref) => _DeviceSalePhotoPicker(ref.watch(evidencePhotoPickerProvider)),
);

/// Arguments for [RecordSaleScreen].
class RecordSaleArgs {
  final WorkerTenancyOverview primaryTenancy;
  final List<WorkerTenancyOverview> allActiveTenancies;
  final List<HarvestRemainingSummary> unsoldHarvests;

  /// The plot owner is recording; the worker is asked to agree afterwards.
  final bool recordedByOwner;

  const RecordSaleArgs({
    required this.primaryTenancy,
    required this.allActiveTenancies,
    this.unsoldHarvests = const [],
    this.recordedByOwner = false,
  });
}

/// External sale reporting screen (`UC-17-T3`, `T4`, `T5`, `T8`, `T9`).
class RecordSaleScreen extends ConsumerStatefulWidget {
  final RecordSaleArgs args;

  const RecordSaleScreen({
    super.key,
    required this.args,
  });

  @override
  ConsumerState<RecordSaleScreen> createState() => _RecordSaleScreenState();
}

class _RecordSaleScreenState extends ConsumerState<RecordSaleScreen> {
  final _collectorController = TextEditingController();
  final _dateController = TextEditingController();
  final _deductionController = TextEditingController();
  final _nettoController = TextEditingController();
  final _priceController = TextEditingController();
  final _adjustmentController = TextEditingController();
  final _adjustmentNoteController = TextEditingController();
  final _totalOnReceiptController = TextEditingController();

  final Map<String, TextEditingController> _plotKgControllers = {};
  final Set<String> _selectedPlotIds = {};
  final Set<String> _selectedHarvestIds = {};

  PickedSalePhoto? _photo;
  bool _multiPlot = false;
  bool _hasOtherUnregisteredPlot = false;
  bool _isEstimatedKg = false;
  bool _isBrondolan = false;
  QualityPenaltyReason? _qualityReason;
  int? _suggestedLastDeductionGram;
  String? _errorText;
  bool _saving = false;
  bool _adjustmentIsBonus = false;
  bool _onLastStep = false;

  bool get _isSplit => _multiPlot || _hasOtherUnregisteredPlot;

  DateTime get _today {
    final now = ref.read(clockProvider).localToday();
    return DateTime(now.year, now.month, now.day);
  }

  /// Transport costs reduce the receipt total, bonuses add to it.
  int get _adjustmentRupiah {
    final amount = parseRupiahInput(_adjustmentController.text) ?? 0;
    return _adjustmentIsBonus ? amount : -amount;
  }

  @override
  void initState() {
    super.initState();
    _dateController.text = _today.toIso8601String().substring(0, 10);
    _selectedPlotIds.add(widget.args.primaryTenancy.plot.id);
    for (final t in widget.args.allActiveTenancies) {
      _plotKgControllers[t.plot.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _collectorController.dispose();
    _dateController.dispose();
    _deductionController.dispose();
    _nettoController.dispose();
    _priceController.dispose();
    _adjustmentController.dispose();
    _adjustmentNoteController.dispose();
    _totalOnReceiptController.dispose();
    for (final c in _plotKgControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  ExternalSaleCalculation? _tryComputeCalculation() {
    final netto = parseKgToGram(_nettoController.text.trim());
    if (netto == null || netto <= 0) return null;
    return calculateExternalSale(
      receiptTotalNettoGram: netto,
      pricePerKg: parseRupiahInput(_priceController.text),
      adjustmentRupiah: _adjustmentRupiah,
      totalOnReceiptRupiah: parseRupiahInput(_totalOnReceiptController.text),
    );
  }

  Future<void> _onCollectorChanged(String value) async {
    final last = await ref.read(gardenRepositoryProvider).getLastDeductionForCollector(
      plotId: widget.args.primaryTenancy.plot.id,
      collectorName: value,
    );
    if (!mounted) return;
    setState(() => _suggestedLastDeductionGram = last);
  }

  Future<void> _pickPhoto(ReceiptPhotoSource source) async {
    final picked = await pickPhotoOrExplain(
      context,
      () => ref.read(salePhotoPickerProvider).pickPhoto(source),
    );
    if (!mounted || picked == null) return;
    setState(() => _photo = picked);
  }

  void _suggestMixedSplit() {
    final netto = parseKgToGram(_nettoController.text.trim());
    if (netto == null || netto <= 0) return;
    final selected = widget.args.allActiveTenancies
        .where((t) => _selectedPlotIds.contains(t.plot.id))
        .toList();
    if (selected.isEmpty) return;

    final inputs = selected.map((t) {
      final plotHarvests = widget.args.unsoldHarvests
          .where((h) => h.harvest.plotId == t.plot.id)
          .toList();
      final totalFieldGram = plotHarvests.fold<int>(
        0,
        (s, h) => s + (h.harvest.fieldWeightGram ?? 0),
      );
      final totalUnits = plotHarvests.fold<int>(
        0,
        (s, h) => s + (h.harvest.unitCount ?? 0),
      );
      return MixedPlotSuggestionInput(
        plotId: t.plot.id,
        fieldWeightGram: totalFieldGram > 0 ? totalFieldGram : null,
        unitCount: totalUnits > 0 ? totalUnits : null,
        areaM2: t.plot.areaM2,
      );
    }).toList();

    final suggestion = suggestMixedPlotGrams(
      totalNettoGram: netto,
      plots: inputs,
    );
    setState(() {
      _isEstimatedKg = true;
      for (final entry in suggestion.gramsByPlotId.entries) {
        _plotKgControllers[entry.key]?.text = formatKg(
          entry.value,
          withUnit: false,
        );
      }
    });
  }

  List<ExternalSalePlotSlice> _buildSlices(int netto) {
    final slices = <ExternalSalePlotSlice>[];
    if (!_isSplit) {
      final t = widget.args.primaryTenancy;
      slices.add(
        ExternalSalePlotSlice(
          plotId: t.plot.id,
          tenancyId: t.tenancy.id,
          plotName: t.plot.name,
          commodity: t.plot.commodity,
          ownerShareBp: t.activeRule?.ownerShareBp ?? 5000,
          nettoGram: netto,
          isEstimatedKg: _isEstimatedKg,
        ),
      );
    } else {
      for (final t in widget.args.allActiveTenancies) {
        if (!_selectedPlotIds.contains(t.plot.id)) continue;
        final g = parseKgToGram(_plotKgControllers[t.plot.id]?.text.trim() ?? '');
        if (g == null || g <= 0) continue;
        slices.add(
          ExternalSalePlotSlice(
            plotId: t.plot.id,
            tenancyId: t.tenancy.id,
            plotName: t.plot.name,
            commodity: t.plot.commodity,
            ownerShareBp: t.activeRule?.ownerShareBp ?? 5000,
            nettoGram: g,
            isEstimatedKg: _isEstimatedKg,
          ),
        );
      }
    }
    return slices;
  }

  /// What each plot's owner and the worker receive, computed by the same R5/R4
  /// rules used when saving. Null until price, weights, and share rules exist.
  List<PlotAllocationResult>? _previewShares(ExternalSaleCalculation? calc) {
    final value = calc?.effectiveReceiptValueRupiah;
    if (calc == null || value == null || value < 0) return null;
    final slices = _buildSlices(calc.receiptTotalNettoGram);
    final sum = slices.fold<int>(0, (total, s) => total + s.nettoGram);
    if (slices.isEmpty ||
        sum > calc.receiptTotalNettoGram ||
        (!_hasOtherUnregisteredPlot && sum != calc.receiptTotalNettoGram)) {
      return null;
    }
    final hasEveryRule = slices.every(
      (s) =>
          _tenancyOf(s.plotId)?.activeRule != null,
    );
    if (!hasEveryRule) return null;
    return allocateReceiptToPlots(
      totalNettoGram: calc.receiptTotalNettoGram,
      totalValueRupiah: value,
      allowUnregisteredPlotRemainder: _hasOtherUnregisteredPlot,
      allocations: [
        for (final s in slices)
          PlotAllocationInput(
            plotId: s.plotId,
            tenancyId: s.tenancyId,
            plotName: s.plotName,
            commodity: s.commodity,
            ownerShareBp: s.ownerShareBp,
            nettoGram: s.nettoGram,
          ),
      ],
    );
  }

  WorkerTenancyOverview? _tenancyOf(String plotId) {
    if (widget.args.primaryTenancy.plot.id == plotId) {
      return widget.args.primaryTenancy;
    }
    for (final t in widget.args.allActiveTenancies) {
      if (t.plot.id == plotId) return t;
    }
    return null;
  }

  /// Checks the receipt numbers before the last step, naming what is missing.
  void _next() {
    final l10n = AppLocalizations.of(context)!;
    final netto = parseKgToGram(_nettoController.text.trim());
    final deduction = _deductionController.text.trim();
    final missingWeight = netto == null || netto <= 0;
    final missingCollector = _collectorController.text.trim().isEmpty;
    final error = missingWeight && missingCollector
        ? l10n.gardenSaleRequiredError
        : missingCollector
        ? l10n.gardenSaleCollectorMissingError
        : missingWeight
        ? l10n.gardenSaleWeightMissingError
        : deduction.isNotEmpty && parseKgToGram(deduction) == null
        ? l10n.gardenSaleDeductionUnreadableError
        : null;
    FocusScope.of(context).unfocus();
    setState(() {
      _errorText = error;
      _onLastStep = error == null;
    });
  }

  void _back() => setState(() {
    _onLastStep = false;
    _errorText = null;
  });

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _saving) return;
    final l10n = AppLocalizations.of(context)!;

    final netto = parseKgToGram(_nettoController.text.trim());
    if (netto == null || netto <= 0) return;

    final saleDateYmd = _dateController.text;
    final repo = ref.read(gardenRepositoryProvider);

    // Check duplicate collector sale on same plot & date (`UC-17`).
    final dup = await repo.findExistingCollectorSaleOnDate(
      plotId: widget.args.primaryTenancy.plot.id,
      dateYmd: saleDateYmd,
    );
    if (dup != null && mounted) {
      final isSame = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.gardenDuplicateCollectorTitle),
          content: Text(l10n.gardenDuplicateCollectorBody(dup.collectorName)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.gardenDuplicateRecordNewButton),
            ),
            FilledButton(
              key: const Key('sale_duplicate_same_button'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.gardenDuplicateUseExistingButton),
            ),
          ],
        ),
      );
      if (isSame == null) return;
      if (isSame) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
    }

    final slices = _buildSlices(netto);
    if (_isSplit) {
      final sumGram = slices.fold<int>(0, (s, e) => s + e.nettoGram);
      final validSum = _hasOtherUnregisteredPlot
          ? (sumGram > 0 && sumGram <= netto)
          : (sumGram == netto);
      if (!validSum) {
        setState(() {
          _errorText = l10n.gardenSplitKgMismatchError(formatKg(netto));
        });
        return;
      }
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      final ded = parseKgToGram(_deductionController.text.trim());

      final links = <HarvestSaleLinkInput>[];
      for (final h in widget.args.unsoldHarvests) {
        if (!_selectedHarvestIds.contains(h.harvest.id)) continue;
        final matchingSlice = slices.where((s) => s.plotId == h.harvest.plotId);
        if (matchingSlice.isEmpty) continue;
        final linkGram = h.remainingGram > 0
            ? (h.remainingGram < matchingSlice.first.nettoGram
                ? h.remainingGram
                : matchingSlice.first.nettoGram)
            : matchingSlice.first.nettoGram;
        links.add(
          HarvestSaleLinkInput(
            plotId: h.harvest.plotId,
            harvestId: h.harvest.id,
            gram: linkGram,
          ),
        );
      }

      final result = await repo.recordExternalSale(
        collectorName: _collectorController.text.trim(),
        dateYmd: saleDateYmd,
        receiptTotalNettoGram: netto,
        deductionGram: ded,
        pricePerKg: parseRupiahInput(_priceController.text),
        adjustmentRupiah: _adjustmentRupiah,
        adjustmentNote: _adjustmentNoteController.text.trim().isEmpty
            ? null
            : _adjustmentNoteController.text.trim(),
        totalOnReceiptRupiah: parseRupiahInput(
          _totalOnReceiptController.text,
        ),
        photoPath: _photo?.localPath,
        photoSource: _photo?.source,
        photoSha256: _photo != null ? computePhotoSha256Hex(_photo!.bytes) : null,
        qualityReason: _qualityReason,
        isBrondolan: _isBrondolan,
        hasUnregisteredOtherPlot: _hasOtherUnregisteredPlot,
        recordedByOwner: widget.args.recordedByOwner,
        plotSlices: slices,
        harvestLinks: links,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.gardenSaleSaved)),
      );
      Navigator.of(context).pop(result);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final calc = _tryComputeCalculation();

    return PopScope(
      canPop: !_onLastStep,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _back();
      },
      child: Scaffold(
        key: const Key('record_sale_screen'),
        appBar: AppBar(title: Text(l10n.gardenSaleScreenTitle)),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  key: ValueKey(_onLastStep),
                  padding: const EdgeInsets.all(AppTheme.screenPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _StepBar(onLastStep: _onLastStep),
                      const SizedBox(height: AppTheme.screenPadding),
                      Text(
                        widget.args.primaryTenancy.plot.name,
                        key: const Key('sale_plot_name_header'),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_onLastStep)
                        ..._confirmStep(l10n, calc)
                      else
                        ..._numbersStep(l10n, calc),
                      if (_errorText != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _errorText!,
                          key: const Key('sale_error_text'),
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
                child: SizedBox(
                  width: double.infinity,
                  child: _onLastStep
                      ? FilledButton(
                          key: const Key('sale_submit_button'),
                          onPressed: _saving ? null : _submit,
                          child: Text(l10n.gardenSaleSubmitButton),
                        )
                      : FilledButton(
                          key: const Key('sale_next_button'),
                          onPressed: _next,
                          child: Text(l10n.gardenSaleNextButton),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _numbersStep(
    AppLocalizations l10n,
    ExternalSaleCalculation? calc,
  ) {
    const gap = SizedBox(height: AppTheme.cardGap);
    return [
      Text(l10n.gardenSaleNumbersTitle, style: AppTheme.questionTitleStyle),
      const SizedBox(height: AppTheme.screenPadding),
      ..._photoButtons(l10n),
      const SizedBox(height: AppTheme.screenPadding),
      TextField(
        key: const Key('sale_collector_field'),
        controller: _collectorController,
        onChanged: _onCollectorChanged,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: l10n.gardenCollectorNameLabel),
      ),
      gap,
      TextField(
        key: const Key('sale_netto_field'),
        controller: _nettoController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: l10n.gardenNettoKgLabel),
      ),
      gap,
      _rupiahField(
        key: const Key('sale_price_field'),
        controller: _priceController,
        label: l10n.gardenPricePerKgLabel,
        helper: l10n.gardenPriceEmptyHint,
      ),
      gap,
      _rupiahField(
        key: const Key('sale_total_on_receipt_field'),
        controller: _totalOnReceiptController,
        label: l10n.gardenTotalOnReceiptLabel,
      ),
      if (calc != null) ..._calculationNotice(l10n, calc),
      gap,
      _otherSection(l10n),
    ];
  }

  Widget _rupiahField({
    required Key key,
    required TextEditingController controller,
    required String label,
    String? helper,
  }) => TextField(
    key: key,
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: const [RupiahInputFormatter()],
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      helperMaxLines: 2,
      prefixText: 'Rp',
    ),
  );

  List<Widget> _photoButtons(AppLocalizations l10n) {
    final source = _photo?.source;
    return [
      if (source == null) ...[
        Text(l10n.gardenSalePhotoOptionalHint),
        const SizedBox(height: 8),
      ] else ...[
        Align(
          alignment: Alignment.centerLeft,
          child: source == ReceiptPhotoSource.camera
              ? Chip(
                  key: const Key('sale_photo_attached_badge'),
                  avatar: const Icon(Icons.check, size: 18),
                  label: Text(l10n.photoAttachedLabel),
                )
              : Chip(
                  key: const Key('sale_from_gallery_badge'),
                  avatar: const Icon(Icons.check, size: 18),
                  label: Text(l10n.gardenPhotoFromGalleryBadge),
                ),
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton.icon(
        key: const Key('sale_camera_photo_button'),
        onPressed: () => _pickPhoto(ReceiptPhotoSource.camera),
        icon: const Icon(Icons.photo_camera_outlined),
        label: Text(
          source == null
              ? l10n.gardenSaleCameraPhotoButton
              : l10n.gardenPhotoRetakeButton,
        ),
      ),
      TextButton.icon(
        key: const Key('sale_gallery_photo_button'),
        onPressed: () => _pickPhoto(ReceiptPhotoSource.gallery),
        icon: const Icon(Icons.photo_library_outlined),
        label: Text(l10n.gardenSaleGalleryPhotoButton),
      ),
    ];
  }

  List<Widget> _calculationNotice(
    AppLocalizations l10n,
    ExternalSaleCalculation calc,
  ) {
    if (calc.isPricePending) {
      return [
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            key: const Key('sale_price_pending_badge'),
            label: Text(l10n.gardenPricePendingLabel),
          ),
        ),
      ];
    }
    if (calc.isCalculationMismatch) {
      return [
        const SizedBox(height: 8),
        _Notice(
          key: const Key('sale_calculation_mismatch_banner'),
          text: l10n.gardenCalculationMismatchHint,
        ),
      ];
    }
    if (calc.totalOnReceiptRupiah == null) return const [];
    return [
      const SizedBox(height: 8),
      Row(
        key: const Key('sale_calculation_match'),
        children: [
          const Icon(Icons.check, color: AppTheme.primaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.gardenCalculationMatchLabel,
              style: const TextStyle(
                color: AppTheme.primaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  Widget _otherSection(AppLocalizations l10n) {
    const gap = SizedBox(height: AppTheme.cardGap);
    final isPalm =
        widget.args.primaryTenancy.plot.commodity == PlotCommodity.oilPalm;
    return AppSurfaceCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: const Key('sale_other_section'),
        maintainState: true,
        shape: const Border(),
        title: Text(l10n.gardenSaleOtherTitle),
        subtitle: Text(l10n.gardenSaleOtherHint),
        childrenPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppDateField(
            key: const Key('sale_date_field'),
            controller: _dateController,
            label: l10n.gardenSaleDateLabel,
            lastDate: _today,
          ),
          gap,
          SegmentedButton<bool>(
            key: const Key('sale_adjustment_kind_selector'),
            segments: [
              ButtonSegment(
                value: false,
                label: Text(l10n.gardenAdjustmentCostOption),
              ),
              ButtonSegment(
                value: true,
                label: Text(l10n.gardenAdjustmentBonusOption),
              ),
            ],
            selected: {_adjustmentIsBonus},
            onSelectionChanged: (v) =>
                setState(() => _adjustmentIsBonus = v.first),
          ),
          const SizedBox(height: 8),
          _rupiahField(
            key: const Key('sale_adjustment_field'),
            controller: _adjustmentController,
            label: l10n.gardenAdjustmentRupiahLabel,
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('sale_adjustment_note_field'),
            controller: _adjustmentNoteController,
            decoration: InputDecoration(
              labelText: l10n.gardenAdjustmentNoteLabel,
            ),
          ),
          gap,
          TextField(
            key: const Key('sale_deduction_field'),
            controller: _deductionController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.gardenDeductionKgLabel,
            ),
          ),
          if (_suggestedLastDeductionGram != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                key: const Key('sale_last_deduction_chip'),
                label: Text(
                  l10n.gardenLastDeductionOffer(
                    formatKg(_suggestedLastDeductionGram!),
                  ),
                ),
                onPressed: () => _deductionController.text = formatKg(
                  _suggestedLastDeductionGram!,
                  withUnit: false,
                ),
              ),
            ),
          ],
          gap,
          DropdownButtonFormField<QualityPenaltyReason?>(
            key: const Key('sale_quality_reason_dropdown'),
            isExpanded: true,
            initialValue: _qualityReason,
            decoration: InputDecoration(
              labelText: l10n.gardenQualityReasonLabel,
            ),
            items: [
              DropdownMenuItem(value: null, child: Text(l10n.gardenQualityNone)),
              DropdownMenuItem(
                value: QualityPenaltyReason.wet,
                child: Text(l10n.gardenQualityWet),
              ),
              DropdownMenuItem(
                value: QualityPenaltyReason.contaminated,
                child: Text(l10n.gardenQualityContaminated),
              ),
              if (isPalm)
                DropdownMenuItem(
                  value: QualityPenaltyReason.unripe,
                  child: Text(l10n.gardenQualityUnripe),
                ),
              DropdownMenuItem(
                value: QualityPenaltyReason.other,
                child: Text(l10n.gardenQualityOther),
              ),
            ],
            onChanged: (v) => setState(() => _qualityReason = v),
          ),
          if (isPalm)
            SwitchListTile(
              key: const Key('sale_brondolan_switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.gardenBrondolanToggle),
              value: _isBrondolan,
              onChanged: (v) => setState(() => _isBrondolan = v),
            ),
        ],
      ),
    );
  }

  List<Widget> _confirmStep(
    AppLocalizations l10n,
    ExternalSaleCalculation? calc,
  ) {
    return [
      Text(
        _isSplit ? l10n.gardenSaleSplitTitle : l10n.gardenSaleConfirmTitle,
        style: AppTheme.questionTitleStyle,
      ),
      const SizedBox(height: 4),
      Text(
        '${_collectorController.text.trim()} • '
        '${formatKg(calc?.receiptTotalNettoGram ?? 0)} • '
        '${formatDateForPeople(_dateController.text)}',
        key: const Key('sale_summary_text'),
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      const SizedBox(height: AppTheme.screenPadding),
      if (_isSplit) ...[
        ..._splitFields(l10n, calc?.receiptTotalNettoGram ?? 0),
        const SizedBox(height: AppTheme.cardGap),
      ],
      _shareCard(l10n, calc),
      const SizedBox(height: AppTheme.cardGap),
      if (widget.args.unsoldHarvests.isNotEmpty) ...[
        _harvestLinks(l10n),
        const SizedBox(height: AppTheme.cardGap),
      ],
      if (widget.args.allActiveTenancies.length > 1)
        SwitchListTile(
          key: const Key('sale_multi_plot_switch'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.gardenMultiPlotSplitToggle),
          value: _multiPlot,
          onChanged: (v) => _setSplit(() => _multiPlot = v),
        ),
      SwitchListTile(
        key: const Key('sale_other_unregistered_plot_switch'),
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.gardenHasOtherUnregisteredPlotToggle),
        value: _hasOtherUnregisteredPlot,
        onChanged: (v) => _setSplit(() => _hasOtherUnregisteredPlot = v),
      ),
    ];
  }

  void _setSplit(VoidCallback change) => setState(() {
    change();
    _errorText = null;
    if (!_isSplit) _isEstimatedKg = false;
  });

  List<Widget> _splitFields(AppLocalizations l10n, int netto) {
    final sum = _buildSlices(netto).fold<int>(0, (t, s) => t + s.nettoGram);
    final rest = netto - sum;
    final restText = rest < 0
        ? l10n.gardenSplitOverLabel(formatKg(-rest))
        : rest == 0
        ? l10n.gardenSplitExactLabel(formatKg(netto))
        : _hasOtherUnregisteredPlot && sum > 0
        ? l10n.gardenSplitRestLabel(formatKg(rest))
        : l10n.gardenSplitShortLabel(formatKg(rest));
    final isOk = rest == 0 || (rest > 0 && sum > 0 && _hasOtherUnregisteredPlot);

    return [
      for (final t in widget.args.allActiveTenancies) ...[
        CheckboxListTile(
          key: Key('sale_plot_check_${t.plot.id}'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _selectedPlotIds.contains(t.plot.id),
          title: Text(t.plot.name),
          onChanged: (checked) => setState(() {
            if (checked == true) {
              _selectedPlotIds.add(t.plot.id);
            } else {
              _selectedPlotIds.remove(t.plot.id);
            }
          }),
        ),
        if (_selectedPlotIds.contains(t.plot.id))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextField(
              key: Key('sale_plot_kg_${t.plot.id}'),
              controller: _plotKgControllers[t.plot.id],
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: '${t.plot.name} (kg)'),
            ),
          ),
      ],
      Text(
        restText,
        key: const Key('sale_split_rest_text'),
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: isOk ? AppTheme.primaryColor : AppTheme.warningTextColor,
        ),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        key: const Key('sale_suggest_estimated_kg_button'),
        onPressed: _suggestMixedSplit,
        child: Text(l10n.gardenSuggestEstimatedKgButton),
      ),
      const SizedBox(height: 8),
      _Notice(text: l10n.gardenMultiPlotPhotoNotice),
    ];
  }

  Widget _shareCard(AppLocalizations l10n, ExternalSaleCalculation? calc) {
    if (calc != null && calc.effectiveReceiptValueRupiah == null) {
      return _Notice(
        key: const Key('sale_share_pending'),
        text: l10n.gardenPricePendingLabel,
      );
    }
    final shares = _previewShares(calc);
    if (shares == null) return const SizedBox.shrink();
    final workerShare = shares.fold<int>(
      0,
      (sum, a) => sum + (a.workerShareRupiah ?? 0),
    );
    return AppDarkHeroCard(
      key: const Key('sale_share_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.gardenSaleWorkerShareLabel,
            style: const TextStyle(
              color: AppTheme.onDarkGreenMutedColor,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupiah(workerShare),
              style: const TextStyle(
                color: AppTheme.highlightAccentColor,
                fontSize: 36,
                fontWeight: FontWeight.w700,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final a in shares)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 8,
                children: [
                  Text(
                    l10n.gardenSaleOwnerShareLabel(a.plotName),
                    style: const TextStyle(
                      color: AppTheme.onDarkGreenMutedColor,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    formatRupiah(a.ownerShareRupiah ?? 0),
                    style: const TextStyle(
                      color: AppTheme.onPrimaryColor,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _harvestLinks(AppLocalizations l10n) => AppSurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.gardenLinkHarvestsTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (final h in widget.args.unsoldHarvests)
          CheckboxListTile(
            key: Key('sale_harvest_${h.harvest.id}'),
            contentPadding: EdgeInsets.zero,
            value: _selectedHarvestIds.contains(h.harvest.id),
            title: Text(_harvestDay(h.harvest.timeIso)),
            subtitle: h.remainingGram > 0
                ? Text(l10n.gardenRemainingKgLabel(formatKg(h.remainingGram)))
                : null,
            onChanged: (v) => setState(() {
              if (v == true) {
                _selectedHarvestIds.add(h.harvest.id);
              } else {
                _selectedHarvestIds.remove(h.harvest.id);
              }
            }),
          ),
      ],
    ),
  );

  String _harvestDay(String timeIso) {
    final local = DateTime.tryParse(timeIso)?.toLocal();
    return formatDateForPeople(local?.toIso8601String() ?? timeIso);
  }
}

/// Two-part progress bar, as in `docs/desain` screens 14 and 15.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.onLastStep});

  final bool onLastStep;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      children: [
        for (final isDone in [true, onLastStep])
          Expanded(
            child: Container(
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: isDone ? AppTheme.primaryColor : AppTheme.borderColor,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppTheme.warningBackgroundColor,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: AppTheme.warningTextColor,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
