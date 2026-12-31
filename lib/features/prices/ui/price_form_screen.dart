import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Loaded form metadata for [PriceFormScreen].
class PriceFormData {
  final List<WeighingLocation> locations;
  final List<QualityGrade> qualities;
  final Map<String, int> lastPriceByQuality;
  final List<PricePlan> existingPlans;

  const PriceFormData({
    required this.locations,
    required this.qualities,
    required this.lastPriceByQuality,
    required this.existingPlans,
  });
}

final priceFormDataProvider = FutureProvider.family<PriceFormData, String>((
  ref,
  businessId,
) async {
  final businessRepo = ref.watch(businessRepositoryProvider);
  final priceRepo = ref.watch(priceRepositoryProvider);

  final locations = (await businessRepo.listLocations(businessId))
      .where((l) => l.isActive)
      .toList(growable: false);
  final qualities = (await businessRepo.listQualities(businessId))
      .where((q) => q.isActive)
      .toList(growable: false);
  final existingPlans = await priceRepo.listPricePlans(businessId: businessId);

  final lastPriceByQuality = <String, int>{};
  for (final q in qualities) {
    final last = await priceRepo.getLastPriceForQuality(
      businessId: businessId,
      qualityId: q.id,
    );
    if (last != null) {
      lastPriceByQuality[q.id] = last.pricePerKg;
    }
  }

  return PriceFormData(
    locations: locations,
    qualities: qualities,
    lastPriceByQuality: lastPriceByQuality,
    existingPlans: existingPlans,
  );
});

class _OutlierItem {
  final String qualityName;
  final int oldPrice;
  final int newPrice;

  const _OutlierItem({
    required this.qualityName,
    required this.oldPrice,
    required this.newPrice,
  });
}

/// Screen to enter price plans for today (1 day) or a range of >= 7 days
/// (`UC-06-T3`).
///
/// Rejects 2–6 day ranges (K2), warns on overlapping date ranges, and prompts
/// with old vs new price side-by-side when a price differs by >20% (K4).
class PriceFormScreen extends ConsumerStatefulWidget {
  final String businessId;

  const PriceFormScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<PriceFormScreen> createState() => _PriceFormScreenState();
}

class _PriceFormScreenState extends ConsumerState<PriceFormScreen> {
  bool _isTodayOnly = true;
  String? _selectedLocationId;
  late final TextEditingController _startDateController;
  late final TextEditingController _endDateController;
  final Map<String, TextEditingController> _priceControllers = {};

  String? _errorMessage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final today = ref.read(clockProvider).localToday();
    final todayYmd = formatYmdDate(today);
    _startDateController = TextEditingController(text: todayYmd);
    _endDateController = TextEditingController(text: todayYmd);
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    for (final c in _priceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerForQuality(String qualityId) {
    return _priceControllers.putIfAbsent(
      qualityId,
      () => TextEditingController(),
    );
  }

  int? _parseRupiahInput(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s.,]'), '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  void _selectTodayMode() {
    final todayYmd = formatYmdDate(ref.read(clockProvider).localToday());
    setState(() {
      _isTodayOnly = true;
      _startDateController.text = todayYmd;
      _endDateController.text = todayYmd;
      _errorMessage = null;
    });
  }

  void _selectRangeMode() {
    final today = ref.read(clockProvider).localToday();
    final startYmd = formatYmdDate(today);
    final endYmd = formatYmdDate(today.add(const Duration(days: 6)));
    setState(() {
      _isTodayOnly = false;
      _startDateController.text = startYmd;
      _endDateController.text = endYmd;
      _errorMessage = null;
    });
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final now = ref.read(clockProvider).localToday();
    final initial = parseYmdDate(controller.text.trim()) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.utc(now.year - 2, 1, 1),
      lastDate: DateTime.utc(now.year + 2, 12, 31),
    );
    if (picked != null) {
      setState(() {
        controller.text = formatYmdDate(picked);
        _errorMessage = null;
      });
    }
  }

  String _rangeErrorText(AppLocalizations l10n, PriceRangeError error) {
    return switch (error) {
      PriceRangeError.shortRangeNotAllowed => l10n.priceRangeShortError,
      PriceRangeError.endBeforeStart => l10n.priceRangeOrderError,
      PriceRangeError.invalidDateFormat => l10n.priceRangeInvalidDateError,
    };
  }

  Future<bool> _confirmOutliers(
    AppLocalizations l10n,
    List<_OutlierItem> outliers,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          key: const Key('price_outlier_dialog'),
          title: Text(l10n.priceOutlierDialogTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.priceOutlierDialogBody,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                for (final item in outliers) ...[
                  Text(
                    item.qualityName,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.backgroundColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.priceOutlierOldLabel,
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatRupiah(item.oldPrice),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.warningBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.priceOutlierNewLabel,
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: AppTheme.warningTextColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formatRupiah(item.newPrice),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.warningTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('price_outlier_cancel_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              key: const Key('price_outlier_confirm_button'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, AppTheme.secondaryButtonMinHeight),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.priceOutlierConfirmButton),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Future<void> _save(PriceFormData formData) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;

    final validFrom = _startDateController.text.trim();
    final validUntil = _isTodayOnly
        ? validFrom
        : _endDateController.text.trim();

    final rangeValidation = validatePriceDateRange(
      validFrom: validFrom,
      validUntil: validUntil,
    );
    if (!rangeValidation.isValid) {
      setState(() {
        _errorMessage = _rangeErrorText(l10n, rangeValidation.error!);
      });
      return;
    }

    final qualityInputs = <QualityPriceInput>[];
    final outliers = <_OutlierItem>[];

    for (final quality in formData.qualities) {
      final raw = _controllerForQuality(quality.id).text.trim();
      if (raw.isEmpty) continue;

      final parsed = _parseRupiahInput(raw);
      if (parsed == null || !isValidPricePerKg(parsed)) {
        setState(() {
          _errorMessage = l10n.priceValueInvalidError;
        });
        return;
      }

      qualityInputs.add(
        QualityPriceInput(qualityId: quality.id, pricePerKg: parsed),
      );

      final lastPrice = formData.lastPriceByQuality[quality.id];
      if (isPriceOutlier(newPricePerKg: parsed, lastPricePerKg: lastPrice)) {
        outliers.add(
          _OutlierItem(
            qualityName: quality.name,
            oldPrice: lastPrice!,
            newPrice: parsed,
          ),
        );
      }
    }

    if (qualityInputs.isEmpty) {
      setState(() {
        _errorMessage = l10n.priceValueRequiredError;
      });
      return;
    }

    setState(() => _errorMessage = null);

    if (outliers.isNotEmpty) {
      final confirmed = await _confirmOutliers(l10n, outliers);
      if (!confirmed || !mounted) return;
    }

    setState(() => _isSaving = true);
    try {
      await ref
          .read(priceRepositoryProvider)
          .savePricePlans(
            businessId: widget.businessId,
            locationId: _selectedLocationId,
            validFrom: validFrom,
            validUntil: validUntil,
            qualityPrices: qualityInputs,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      if (!mounted) return;
      ref.invalidate(priceFormDataProvider(widget.businessId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.priceSavedMessage)),
      );
      Navigator.of(context).pop(true);
    } on InvalidPriceRangeException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _rangeErrorText(l10n, e.error);
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final formAsync = ref.watch(priceFormDataProvider(widget.businessId));

    return Scaffold(
      key: const Key('price_form_screen'),
      appBar: AppBar(title: Text(l10n.priceFormTitle)),
      body: SafeArea(
        child: formAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(error.toString()),
          ),
          data: (formData) {
            final validFrom = _startDateController.text.trim();
            final validUntil = _isTodayOnly
                ? validFrom
                : _endDateController.text.trim();
            final rangeValid = validatePriceDateRange(
              validFrom: validFrom,
              validUntil: validUntil,
            ).isValid;

            final overlaps = <PricePlan>[];
            if (rangeValid) {
              for (final quality in formData.qualities) {
                final found = findOverlappingPricePlans(
                  existingPlans: formData.existingPlans,
                  qualityId: quality.id,
                  locationId: _selectedLocationId,
                  validFrom: validFrom,
                  validUntil: validUntil,
                  businessId: widget.businessId,
                );
                for (final plan in found) {
                  if (!overlaps.any((p) => p.id == plan.id)) {
                    overlaps.add(plan);
                  }
                }
              }
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                        // ── Period selector ───────────────────────────────
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  l10n.priceFormPeriodLabel,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ChoiceChip(
                                      key: const Key('price_mode_today'),
                                      label: Text(l10n.priceFormTodayOption),
                                      selected: _isTodayOnly,
                                      onSelected: (_) => _selectTodayMode(),
                                    ),
                                    ChoiceChip(
                                      key: const Key('price_mode_range'),
                                      label: Text(l10n.priceFormRangeOption),
                                      selected: !_isTodayOnly,
                                      onSelected: (_) => _selectRangeMode(),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  key: const Key('price_start_date_field'),
                                  controller: _startDateController,
                                  decoration: InputDecoration(
                                    labelText: l10n.priceFormStartDateLabel,
                                    suffixIcon: IconButton(
                                      onPressed: () =>
                                          _pickDate(_startDateController),
                                      icon: const Icon(
                                        Icons.calendar_today_outlined,
                                      ),
                                    ),
                                  ),
                                  onChanged: (_) =>
                                      setState(() => _errorMessage = null),
                                ),
                                if (!_isTodayOnly) ...[
                                  const SizedBox(height: 12),
                                  TextField(
                                    key: const Key('price_end_date_field'),
                                    controller: _endDateController,
                                    decoration: InputDecoration(
                                      labelText: l10n.priceFormEndDateLabel,
                                      suffixIcon: IconButton(
                                        onPressed: () =>
                                            _pickDate(_endDateController),
                                        icon: const Icon(
                                          Icons.calendar_today_outlined,
                                        ),
                                      ),
                                    ),
                                    onChanged: (_) =>
                                        setState(() => _errorMessage = null),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                        // ── Location selector ─────────────────────────────
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.priceFormLocationLabel,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ChoiceChip(
                                      key: const Key('price_location_all'),
                                      label: Text(l10n.pricesAllLocations),
                                      selected: _selectedLocationId == null,
                                      onSelected: (_) => setState(
                                        () => _selectedLocationId = null,
                                      ),
                                    ),
                                    for (final loc in formData.locations)
                                      ChoiceChip(
                                        key: Key('price_location_${loc.id}'),
                                        label: Text(loc.name),
                                        selected: _selectedLocationId == loc.id,
                                        onSelected: (_) => setState(
                                          () => _selectedLocationId = loc.id,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                        // ── Overlap warning banner ────────────────────────
                        if (overlaps.isNotEmpty) ...[
                          Container(
                            key: const Key('price_overlap_warning'),
                            decoration: BoxDecoration(
                              color: AppTheme.warningBackgroundColor,
                              borderRadius: BorderRadius.circular(
                                AppTheme.cardRadius,
                              ),
                            ),
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.priceOverlapWarningTitle,
                                  style: const TextStyle(
                                    color: AppTheme.warningTextColor,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  l10n.priceOverlapWarningBody(overlaps.length),
                                  style: const TextStyle(
                                    color: AppTheme.warningTextColor,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppTheme.cardGap),
                        ],
                        // ── Quality price inputs ──────────────────────────
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  l10n.priceFormQualitiesLabel,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 10),
                                for (final quality in formData.qualities) ...[
                                  TextField(
                                    key: Key('price_input_${quality.id}'),
                                    controller: _controllerForQuality(
                                      quality.id,
                                    ),
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: quality.name,
                                      hintText: l10n.priceFormPriceHint,
                                      prefixText: 'Rp ',
                                      suffixText: l10n.pricesPerKgUnit,
                                      helperText:
                                          formData.lastPriceByQuality[quality
                                                  .id] !=
                                              null
                                          ? l10n.priceFormLastPriceHint(
                                              formatRupiah(
                                                formData.lastPriceByQuality[quality
                                                    .id]!,
                                              ),
                                            )
                                          : null,
                                    ),
                                    onChanged: (_) =>
                                        setState(() => _errorMessage = null),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: AppTheme.cardGap),
                          Container(
                            key: const Key('price_form_error'),
                            decoration: BoxDecoration(
                              color: AppTheme.errorBackgroundColor,
                              borderRadius: BorderRadius.circular(
                                AppTheme.cardRadius,
                              ),
                            ),
                            padding: const EdgeInsets.all(14),
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: AppTheme.errorColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
          },
        ),
      ),
      bottomNavigationBar: formAsync.maybeWhen(
        data: (formData) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: FilledButton(
              key: const Key('price_save_button'),
              onPressed: _isSaving ? null : () => _save(formData),
              child: Text(l10n.priceFormSaveButton),
            ),
          ),
        ),
        orElse: () => null,
      ),
    );
  }
}
