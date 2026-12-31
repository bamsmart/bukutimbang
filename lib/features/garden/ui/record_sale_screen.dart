import 'dart:typed_data';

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

  const RecordSaleArgs({
    required this.primaryTenancy,
    required this.allActiveTenancies,
    this.unsoldHarvests = const [],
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
  final _brutoController = TextEditingController();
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

  @override
  void initState() {
    super.initState();
    _selectedPlotIds.add(widget.args.primaryTenancy.plot.id);
    for (final t in widget.args.allActiveTenancies) {
      _plotKgControllers[t.plot.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _collectorController.dispose();
    _brutoController.dispose();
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
    final priceRaw = _priceController.text.trim();
    final price = priceRaw.isEmpty ? null : int.tryParse(priceRaw);
    final adj = int.tryParse(_adjustmentController.text.trim()) ?? 0;
    final totalRaw = _totalOnReceiptController.text.trim();
    final total = totalRaw.isEmpty ? null : int.tryParse(totalRaw);
    return calculateExternalSale(
      receiptTotalNettoGram: netto,
      pricePerKg: price,
      adjustmentRupiah: adj,
      totalOnReceiptRupiah: total,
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
        final kgText = (entry.value / 1000).toString();
        _plotKgControllers[entry.key]?.text = kgText;
      }
    });
  }

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _saving) return;
    final l10n = AppLocalizations.of(context)!;

    final netto = parseKgToGram(_nettoController.text.trim());
    if (netto == null || netto <= 0 || _collectorController.text.trim().isEmpty) {
      setState(() => _errorText = l10n.gardenSaleRequiredError);
      return;
    }

    final todayYmd = ref
        .read(clockProvider)
        .localToday()
        .toIso8601String()
        .substring(0, 10);
    final repo = ref.read(gardenRepositoryProvider);

    // Check duplicate collector sale on same plot & date (`UC-17`).
    final dup = await repo.findExistingCollectorSaleOnDate(
      plotId: widget.args.primaryTenancy.plot.id,
      dateYmd: todayYmd,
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
      if (isSame == true) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
    }

    final slices = <ExternalSalePlotSlice>[];
    if (!_multiPlot && !_hasOtherUnregisteredPlot) {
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
      final bruto = parseKgToGram(_brutoController.text.trim());
      final ded = parseKgToGram(_deductionController.text.trim());
      final priceRaw = _priceController.text.trim();
      final price = priceRaw.isEmpty ? null : int.tryParse(priceRaw);
      final adj = int.tryParse(_adjustmentController.text.trim()) ?? 0;
      final totalRaw = _totalOnReceiptController.text.trim();
      final total = totalRaw.isEmpty ? null : int.tryParse(totalRaw);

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
        dateYmd: todayYmd,
        receiptTotalNettoGram: netto,
        brutoGram: bruto,
        deductionGram: ded,
        pricePerKg: price,
        adjustmentRupiah: adj,
        adjustmentNote: _adjustmentNoteController.text.trim().isEmpty
            ? null
            : _adjustmentNoteController.text.trim(),
        totalOnReceiptRupiah: total,
        photoPath: _photo?.localPath,
        photoSource: _photo?.source,
        photoSha256: _photo != null ? computePhotoSha256Hex(_photo!.bytes) : null,
        qualityReason: _qualityReason,
        isBrondolan: _isBrondolan,
        hasUnregisteredOtherPlot: _hasOtherUnregisteredPlot,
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

    return Scaffold(
      key: const Key('record_sale_screen'),
      appBar: AppBar(title: Text(l10n.gardenSaleScreenTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.args.primaryTenancy.plot.name,
                      key: const Key('sale_plot_name_header'),
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('sale_camera_photo_button'),
                            onPressed: _saving
                                ? null
                                : () => _pickPhoto(ReceiptPhotoSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: Text(l10n.gardenSaleCameraPhotoButton),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('sale_gallery_photo_button'),
                            onPressed: _saving
                                ? null
                                : () => _pickPhoto(ReceiptPhotoSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text(l10n.gardenSaleGalleryPhotoButton),
                          ),
                        ),
                      ],
                    ),
                    if (_photo?.source == ReceiptPhotoSource.camera) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(
                          key: const Key('sale_photo_attached_badge'),
                          avatar: const Icon(Icons.check, size: 18),
                          label: Text(l10n.photoAttachedLabel),
                        ),
                      ),
                    ],
                    if (_photo?.source == ReceiptPhotoSource.gallery) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(
                          key: const Key('sale_from_gallery_badge'),
                          label: Text(l10n.gardenPhotoFromGalleryBadge),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTheme.cardGap),

                    TextField(
                      key: const Key('sale_collector_field'),
                      controller: _collectorController,
                      onChanged: _onCollectorChanged,
                      decoration: InputDecoration(
                        labelText: l10n.gardenCollectorNameLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    if (_suggestedLastDeductionGram != null) ...[
                      const SizedBox(height: 6),
                      ActionChip(
                        key: const Key('sale_last_deduction_chip'),
                        label: Text(
                          l10n.gardenLastDeductionOffer(
                            formatKg(_suggestedLastDeductionGram!),
                          ),
                        ),
                        onPressed: () {
                          _deductionController.text =
                              (_suggestedLastDeductionGram! / 1000).toString();
                        },
                      ),
                    ],
                    const SizedBox(height: AppTheme.cardGap),

                    TextField(
                      key: const Key('sale_netto_field'),
                      controller: _nettoController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.gardenNettoKgLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    TextField(
                      key: const Key('sale_price_field'),
                      controller: _priceController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.gardenPricePerKgLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    TextField(
                      key: const Key('sale_adjustment_field'),
                      controller: _adjustmentController,
                      keyboardType: const TextInputType.numberWithOptions(
                        signed: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.gardenAdjustmentRupiahLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('sale_adjustment_note_field'),
                      controller: _adjustmentNoteController,
                      decoration: InputDecoration(
                        labelText: l10n.gardenAdjustmentNoteLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    TextField(
                      key: const Key('sale_total_on_receipt_field'),
                      controller: _totalOnReceiptController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.gardenTotalOnReceiptLabel,
                        border: const OutlineInputBorder(),
                      ),
                    ),

                    if (calc != null && calc.isPricePending) ...[
                      const SizedBox(height: 8),
                      Chip(
                        key: const Key('sale_price_pending_badge'),
                        label: Text(l10n.gardenPricePendingLabel),
                      ),
                    ],
                    if (calc != null && calc.isCalculationMismatch) ...[
                      const SizedBox(height: 8),
                      Container(
                        key: const Key('sale_calculation_mismatch_banner'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.warningBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.gardenCalculationMismatchBadge,
                          style: const TextStyle(
                            color: AppTheme.warningTextColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),
                    SwitchListTile(
                      key: const Key('sale_brondolan_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.gardenBrondolanToggle),
                      value: _isBrondolan,
                      onChanged: (v) => setState(() => _isBrondolan = v),
                    ),

                    DropdownButtonFormField<QualityPenaltyReason?>(
                      key: const Key('sale_quality_reason_dropdown'),
                      isExpanded: true,
                      initialValue: _qualityReason,
                      decoration: InputDecoration(
                        labelText: l10n.gardenQualityReasonLabel,
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(l10n.gardenQualityNone),
                        ),
                        DropdownMenuItem(
                          value: QualityPenaltyReason.wet,
                          child: Text(l10n.gardenQualityWet),
                        ),
                        DropdownMenuItem(
                          value: QualityPenaltyReason.contaminated,
                          child: Text(l10n.gardenQualityContaminated),
                        ),
                        DropdownMenuItem(
                          value: QualityPenaltyReason.other,
                          child: Text(l10n.gardenQualityOther),
                        ),
                      ],
                      onChanged: (v) => setState(() => _qualityReason = v),
                    ),

                    if (widget.args.allActiveTenancies.length > 1) ...[
                      SwitchListTile(
                        key: const Key('sale_multi_plot_switch'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.gardenMultiPlotSplitToggle),
                        value: _multiPlot,
                        onChanged: (v) => setState(() => _multiPlot = v),
                      ),
                    ],
                    SwitchListTile(
                      key: const Key('sale_other_unregistered_plot_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.gardenHasOtherUnregisteredPlotToggle),
                      value: _hasOtherUnregisteredPlot,
                      onChanged: (v) =>
                          setState(() => _hasOtherUnregisteredPlot = v),
                    ),

                    if (_multiPlot || _hasOtherUnregisteredPlot) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.warningBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          l10n.gardenMultiPlotPhotoNotice,
                          style: const TextStyle(
                            color: AppTheme.warningTextColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        key: const Key('sale_suggest_estimated_kg_button'),
                        onPressed: _suggestMixedSplit,
                        child: Text(l10n.gardenSuggestEstimatedKgButton),
                      ),
                      for (final t in widget.args.allActiveTenancies) ...[
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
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
                              decoration: InputDecoration(
                                labelText: '${t.plot.name} (kg)',
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ),
                      ],
                    ],

                    if (widget.args.unsoldHarvests.isNotEmpty) ...[
                      const SizedBox(height: AppTheme.cardGap),
                      Text(
                        l10n.gardenLinkHarvestsTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      for (final h in widget.args.unsoldHarvests)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _selectedHarvestIds.contains(h.harvest.id),
                          title: Text(h.harvest.timeIso.substring(0, 10)),
                          subtitle: h.remainingGram > 0
                              ? Text(
                                  l10n.gardenRemainingKgLabel(
                                    formatKg(h.remainingGram),
                                  ),
                                )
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
              child: FilledButton(
                key: const Key('sale_submit_button'),
                onPressed: _saving ? null : _submit,
                child: Text(l10n.gardenSaleSubmitButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
