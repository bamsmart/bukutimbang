import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Navigation arguments for [WeighingScreen].
class WeighingScreenArgs {
  final String businessId;
  final String sessionId;
  final String locationId;
  final String sessionDateYmd;
  final String memberId;
  final String memberName;
  final String? existingDraftReceiptId;

  const WeighingScreenArgs({
    required this.businessId,
    required this.sessionId,
    required this.locationId,
    required this.sessionDateYmd,
    required this.memberId,
    required this.memberName,
    this.existingDraftReceiptId,
  });
}

/// Optional photo capture hook so tests and offline devices can supply local
/// photo paths without platform camera crashes (`UC-08-T5`).
abstract interface class WeighingPhotoPicker {
  Future<String?> captureWeighingPhoto();
}

final weighingPhotoPickerProvider = Provider<WeighingPhotoPicker?>((ref) => null);

/// Main weighing screen with large one-handed numeric keypad (>= 56 dp keys),
/// live deduction/netto/price calculation, tara, sacks, photo, special price,
/// and rupiah adjustment (`UC-08-T4`, `T5`, `T9`).
class WeighingScreen extends ConsumerStatefulWidget {
  final WeighingScreenArgs args;

  const WeighingScreen({
    super.key,
    required this.args,
  });

  @override
  ConsumerState<WeighingScreen> createState() => _WeighingScreenState();
}

class _WeighingScreenState extends ConsumerState<WeighingScreen> {
  Business? _business;
  List<QualityGrade> _qualities = const [];
  List<DeductionRule> _allRules = const [];
  List<PricePlan> _allPrices = const [];
  List<int> _recentMemberWeights = const [];

  Receipt? _draft;
  List<WeighingItem> _items = const [];

  String? _selectedQualityId;
  String _weightInput = '';
  final _taraController = TextEditingController();
  final _sackController = TextEditingController();
  final _delivererController = TextEditingController();
  final _specialPriceController = TextEditingController();
  final _specialPriceReasonController = TextEditingController();
  final _adjustmentController = TextEditingController();
  final _adjustmentNoteController = TextEditingController();

  String? _pendingPhotoPath;
  int? _lastSubmittedBruto;
  DateTime? _lastSubmittedAt;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _taraRejected = false;

  // Locks the effective price per quality after the first weighing of that quality
  // on this receipt ("Harga satu nota terkunci sejak timbangan pertamanya").
  final Map<String, int> _lockedPriceByQuality = {};

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _taraController.dispose();
    _sackController.dispose();
    _delivererController.dispose();
    _specialPriceController.dispose();
    _specialPriceReasonController.dispose();
    _adjustmentController.dispose();
    _adjustmentNoteController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;

    final businessRepo = ref.read(businessRepositoryProvider);
    final deductionRepo = ref.read(deductionRepositoryProvider);
    final priceRepo = ref.read(priceRepositoryProvider);
    final weighingRepo = ref.read(weighingRepositoryProvider);

    final business = await businessRepo.getBusinessById(widget.args.businessId);
    final qualities = (await businessRepo.listQualities(widget.args.businessId))
        .where((q) => q.isActive)
        .toList(growable: false);
    final rules = await deductionRepo.listRules(
      businessId: widget.args.businessId,
    );
    final prices = await priceRepo.listPricePlans(
      businessId: widget.args.businessId,
    );
    final recentWeights = await weighingRepo.getRecentMemberWeights(
      businessId: widget.args.businessId,
      memberId: widget.args.memberId,
    );

    // A new draft is only written with its first weighing, so opening this
    // screen and going back leaves nothing behind.
    final draftId = widget.args.existingDraftReceiptId;
    final draft = draftId == null
        ? null
        : await weighingRepo.getReceiptById(draftId);
    final items = draft == null
        ? const <WeighingItem>[]
        : await weighingRepo.listWeighingItems(draft.id);
    for (final item in items) {
      if (item.pricePerKg != null) {
        _lockedPriceByQuality.putIfAbsent(item.qualityId, () => item.pricePerKg!);
      }
    }

    if (!mounted) return;
    setState(() {
      _business = business;
      _qualities = qualities;
      _allRules = rules;
      _allPrices = prices;
      _recentMemberWeights = recentWeights;
      _draft = draft;
      _items = items;
      if (draft != null) {
        _delivererController.text = draft.delivererName ?? '';
        _adjustmentNoteController.text = draft.adjustmentNote ?? '';
        if (draft.adjustmentRupiah != 0) {
          _adjustmentController.text = '${draft.adjustmentRupiah}';
        }
      }
      _selectedQualityId = qualities.isNotEmpty ? qualities.first.id : null;
      _isLoading = false;
    });
  }

  int? _resolvePriceForQuality(String qualityId) {
    final specialText = _specialPriceController.text.replaceAll(
      RegExp(r'[\s.,]'),
      '',
    );
    if (specialText.isNotEmpty) {
      return int.tryParse(specialText);
    }
    if (_lockedPriceByQuality.containsKey(qualityId)) {
      return _lockedPriceByQuality[qualityId];
    }
    final plan = findPrice(
      plans: _allPrices,
      dateYmd: widget.args.sessionDateYmd,
      locationId: widget.args.locationId,
      qualityId: qualityId,
      businessId: widget.args.businessId,
    );
    return plan?.pricePerKg;
  }

  List<DeductionInput> _resolveDeductions(String qualityId) {
    final rules = selectDeductionRules(
      rules: _allRules,
      businessId: widget.args.businessId,
      dateYmd: widget.args.sessionDateYmd,
      locationId: widget.args.locationId,
      qualityId: qualityId,
      memberId: widget.args.memberId,
    );
    return rules.map(DeductionInput.fromRule).toList(growable: false);
  }

  void _onKeypadTap(String key) {
    setState(() {
      _errorMessage = null;
      if (key == 'BACK') {
        if (_weightInput.isNotEmpty) {
          _weightInput = _weightInput.substring(0, _weightInput.length - 1);
        }
      } else if (key == 'CLEAR') {
        _weightInput = '';
      } else {
        _weightInput += key;
      }
    });
  }

  Future<bool> _confirmDialog({
    required Key dialogKey,
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: dialogKey,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('weighing_confirm_dialog_ok'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, AppTheme.secondaryButtonMinHeight),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  Future<void> _attachPhoto() async {
    final picker = ref.read(weighingPhotoPickerProvider);
    final path = picker != null
        ? await picker.captureWeighingPhoto()
        : await ref.read(photoCaptureServiceProvider).captureAndQueue(
              table: 'timbangan',
              rowId: _draft?.id ?? widget.args.businessId,
              fromCamera: true,
            );
    if (path != null && mounted) {
      setState(() {
        _pendingPhotoPath = path;
        _errorMessage = null;
      });
    }
  }

  Future<void> _addWeighing() async {
    if (_isSubmitting || _isLoading || _selectedQualityId == null) return;
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;

    final brutoGram = parseKgToGram(_weightInput);
    if (brutoGram == null || brutoGram <= 0) {
      setState(() => _errorMessage = l10n.weighingInvalidWeightError);
      return;
    }

    final taraGram = _taraController.text.trim().isEmpty
        ? 0
        : (parseKgToGram(_taraController.text) ?? -1);
    if (taraGram < 0 || taraGram >= brutoGram) {
      setState(() {
        _errorMessage = l10n.weighingTaraExceedsBrutoError;
        _taraRejected = true;
      });
      return;
    }

    final sackCount = _sackController.text.trim().isEmpty
        ? 0
        : (int.tryParse(_sackController.text.trim()) ?? -1);
    if (sackCount < 0) {
      setState(() => _errorMessage = l10n.weighingSackCountInvalidError);
      return;
    }

    // K4: Check > 3x unusual weight against member median.
    if (isUnusualWeight(
      candidateGram: brutoGram,
      recentWeightsGram: _recentMemberWeights,
    )) {
      final ok = await _confirmDialog(
        dialogKey: const Key('weighing_unusual_dialog'),
        title: l10n.weighingUnusualWeightTitle,
        body: l10n.weighingUnusualWeightBody(formatKg(brutoGram)),
        confirmLabel: l10n.weighingUnusualWeightConfirm,
      );
      if (!ok || !mounted) return;
    }

    // Rapid duplicate check (same weight within 60 seconds).
    final nowUtc = ref.read(clockProvider).nowUtc();
    if (_lastSubmittedBruto != null &&
        _lastSubmittedAt != null &&
        isDuplicateRapidWeighing(
          previousBrutoGram: _lastSubmittedBruto!,
          previousAtUtc: _lastSubmittedAt!,
          nextBrutoGram: brutoGram,
          nextAtUtc: nowUtc,
        )) {
      final ok = await _confirmDialog(
        dialogKey: const Key('weighing_duplicate_rapid_dialog'),
        title: l10n.weighingDuplicateRapidTitle,
        body: l10n.weighingDuplicateRapidBody(formatKg(brutoGram)),
        confirmLabel: l10n.weighingUnusualWeightConfirm,
      );
      if (!ok || !mounted) return;
    }

    final qualityId = _selectedQualityId!;
    final pricePerKg = _resolvePriceForQuality(qualityId);
    final specialReason = _specialPriceController.text.trim().isNotEmpty
        ? _specialPriceReasonController.text.trim()
        : null;
    final deductions = _resolveDeductions(qualityId);

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _taraRejected = false;
    });

    try {
      _draft ??= await ref
          .read(weighingRepositoryProvider)
          .createDraftReceipt(
            businessId: widget.args.businessId,
            sessionId: widget.args.sessionId,
            memberId: widget.args.memberId,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      final item = await ref
          .read(weighingRepositoryProvider)
          .addWeighingItem(
            businessId: widget.args.businessId,
            receiptId: _draft!.id,
            qualityId: qualityId,
            brutoGram: brutoGram,
            taraGram: taraGram,
            sackCount: sackCount,
            deductions: deductions,
            roundingGram: _business?.roundingGram ?? 0,
            pricePerKg: pricePerKg,
            priceReason: specialReason,
            photoLocalPath: _pendingPhotoPath,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );

      if (pricePerKg != null && specialReason == null) {
        _lockedPriceByQuality.putIfAbsent(qualityId, () => pricePerKg);
      }

      final updatedDraft = await ref
          .read(weighingRepositoryProvider)
          .getReceiptById(_draft!.id);
      final updatedItems = await ref
          .read(weighingRepositoryProvider)
          .listWeighingItems(_draft!.id);

      if (!mounted) return;
      setState(() {
        _draft = updatedDraft;
        _items = updatedItems;
        _weightInput = '';
        _taraController.clear();
        _sackController.clear();
        _pendingPhotoPath = null;
        _lastSubmittedBruto = item.brutoGram;
        _lastSubmittedAt = nowUtc;
      });
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message?.toString() ?? e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _finishToReview() async {
    if (_draft == null || _items.isEmpty || _isSubmitting) return;
    final l10n = AppLocalizations.of(context)!;

    // A weight still on the keypad is not on the receipt yet. Never leave it
    // behind silently: the member would be paid for less than was weighed.
    if (_weightInput.isNotEmpty) {
      final pendingGram = parseKgToGram(_weightInput);
      if (pendingGram == null || pendingGram <= 0) {
        setState(() => _errorMessage = l10n.weighingInvalidWeightError);
        return;
      }
      final addIt = await _confirmDialog(
        dialogKey: const Key('weighing_pending_dialog'),
        title: l10n.weighingPendingTitle(formatKg(pendingGram)),
        body: l10n.weighingPendingBody,
        confirmLabel: l10n.weighingPendingConfirm,
      );
      if (!addIt || !mounted) return;
      await _addWeighing();
      // Still there: the weight was refused or the user backed out.
      if (!mounted || _weightInput.isNotEmpty) return;
    } else if (_taraController.text.trim().isNotEmpty ||
        _sackController.text.trim().isNotEmpty) {
      setState(() => _errorMessage = l10n.weighingPendingTaraError);
      return;
    }

    // Enforce requirePhotoAboveGram if configured on business.
    final photoLimit = _business?.requirePhotoAboveGram;
    if (photoLimit != null &&
        _draft!.totalNettoGram > photoLimit &&
        _items.every((i) => i.photoPath == null)) {
      setState(() => _errorMessage = l10n.weighingPhotoRequiredError);
      return;
    }

    // Apply adjustment & deliverer if entered.
    final rawAdj = _adjustmentController.text.replaceAll(RegExp(r'[\s.]'), '');
    final adj = rawAdj.isEmpty ? 0 : int.tryParse(rawAdj);
    if (adj == null) {
      setState(() => _errorMessage = l10n.weighingAdjustmentInvalidError);
      return;
    }
    final adjNote = _adjustmentNoteController.text.trim();
    if (adj != 0 && adjNote.isEmpty) {
      setState(() => _errorMessage = l10n.weighingAdjustmentNoteRequired);
      return;
    }

    try {
      final updated = await ref
          .read(weighingRepositoryProvider)
          .updateDraftDetails(
            receiptId: _draft!.id,
            adjustmentRupiah: adj,
            adjustmentNote: adj != 0 ? adjNote : null,
            delivererName: _delivererController.text,
          );
      if (!mounted) return;
      setState(() {
        _draft = updated;
        _errorMessage = null;
      });
      if (context.canPop()) {
        await context.push(receiptReviewRoute, extra: updated.id);
        final after = await ref
            .read(weighingRepositoryProvider)
            .getReceiptById(updated.id);
        // Locked meanwhile: this draft can no longer be edited, so go back to
        // the session and let the user pick the next member.
        if (mounted && after?.status != ReceiptStatus.draft) {
          Navigator.of(context).pop();
        }
      }
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message?.toString() ?? e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final parsedGram = parseKgToGram(_weightInput);
    final canOverride = _business?.canOverrideDeduction ?? true;
    const buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(0, AppTheme.primaryButtonMinHeight),
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    );

    return Scaffold(
      key: const Key('weighing_screen'),
      appBar: AppBar(
        title: Text('${l10n.weighingTitle} • ${widget.args.memberName}'),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Large weight readout card ─────────────────────────
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.darkGreenColor,
                        borderRadius: BorderRadius.circular(
                          AppTheme.numberCardRadius,
                        ),
                      ),
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.weighingBrutoLabel,
                            style: const TextStyle(
                              color: AppTheme.onDarkGreenMutedColor,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _weightInput.isEmpty ? '0' : _weightInput,
                              key: const Key('weighing_raw_display'),
                              style: AppTheme.weightNumberStyle.copyWith(
                                color: AppTheme.onPrimaryColor,
                              ),
                            ),
                          ),
                          if (parsedGram != null && parsedGram > 0)
                            Text(
                              l10n.weighingParsedPreview(formatKg(parsedGram)),
                              key: const Key('weighing_parsed_preview'),
                              style: const TextStyle(
                                color: AppTheme.highlightAccentColor,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),
                    // ── Quality chips ─────────────────────────────────────
                    if (_qualities.isNotEmpty)
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final q in _qualities)
                            ChoiceChip(
                              key: Key('weigh_quality_${q.id}'),
                              label: Text(q.name),
                              selected: _selectedQualityId == q.id,
                              onSelected: (_) =>
                                  setState(() => _selectedQualityId = q.id),
                            ),
                        ],
                      ),
                    if (!canOverride) ...[
                      const SizedBox(height: 6),
                      Text(
                        l10n.weighingDeductionReadOnlyHint,
                        key: const Key('weighing_deduction_readonly'),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: AppTheme.cardGap),
                    // ── One-handed large numeric keypad (>= 56 dp) ────────
                    _NumericKeypad(onKeyTap: _onKeypadTap),
                    const SizedBox(height: AppTheme.cardGap),
                    // ── Optional fields: tara, sacks, photo, special price, adjustment
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: const Key('weighing_tara_field'),
                                    controller: _taraController,
                                    onChanged: (_) {
                                      if (!_taraRejected) return;
                                      setState(() {
                                        _taraRejected = false;
                                        _errorMessage = null;
                                      });
                                    },
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: InputDecoration(
                                      labelText: l10n.weighingTaraLabel,
                                      errorText: _taraRejected
                                          ? l10n.weighingTaraCheckHint
                                          : null,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    key: const Key('weighing_sack_field'),
                                    controller: _sackController,
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: l10n.weighingSackCountLabel,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              key: const Key('weighing_photo_button'),
                              onPressed: _attachPhoto,
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: Text(
                                _pendingPhotoPath != null
                                    ? l10n.weighingPhotoAttached
                                    : l10n.weighingAttachPhotoButton,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              key: const Key('weighing_deliverer_field'),
                              controller: _delivererController,
                              decoration: InputDecoration(
                                labelText: l10n.weighingDelivererLabel,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: const Key('weighing_adjustment_field'),
                                    controller: _adjustmentController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          signed: true,
                                        ),
                                    decoration: InputDecoration(
                                      labelText: l10n.weighingAdjustmentLabel,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    key: const Key(
                                      'weighing_adjustment_note_field',
                                    ),
                                    controller: _adjustmentNoteController,
                                    decoration: InputDecoration(
                                      labelText:
                                          l10n.weighingAdjustmentNoteLabel,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_items.isNotEmpty) ...[
                      const SizedBox(height: AppTheme.cardGap),
                      for (final item in _items)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              '${formatKg(item.brutoGram)} → ${formatKg(item.nettoGram)}',
                            ),
                            subtitle: Text(
                              item.deductions.isEmpty
                                  ? l10n.weighingNoDeductionLabel
                                  : item.deductions
                                      .map(
                                        (d) =>
                                            '${d.name}: -${formatKg(d.resultGram)}',
                                      )
                                      .join(', '),
                            ),
                            trailing: Text(
                              item.valueRupiah != null
                                  ? formatRupiah(item.valueRupiah!)
                                  : '-',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
      ),
      // Always on screen: a typed weight only counts after "Tambah timbangan".
      bottomNavigationBar: _isLoading
          ? null
          : SafeArea(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppTheme.surfaceColor,
                  border: Border(
                    top: BorderSide(color: AppTheme.borderColor),
                  ),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_errorMessage != null) ...[
                      Container(
                        key: const Key('weighing_error_banner'),
                        decoration: BoxDecoration(
                          color: AppTheme.errorBackgroundColor,
                          borderRadius: BorderRadius.circular(
                            AppTheme.cardRadius,
                          ),
                        ),
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: AppTheme.errorColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (_draft != null) ...[
                      Text(
                        l10n.weighingTotalBarLabel(
                          formatKg(_draft!.totalNettoGram),
                          _draft!.totalValueRupiah != null
                              ? formatRupiah(_draft!.totalValueRupiah!)
                              : '-',
                        ),
                        key: const Key('weighing_total_bar'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            key: const Key('weighing_add_item_button'),
                            style: buttonStyle,
                            onPressed: _isSubmitting ? null : _addWeighing,
                            child: Text(
                              l10n.weighingAddItemButton,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        if (_draft != null) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('weighing_finish_button'),
                              style: buttonStyle,
                              onPressed: _items.isEmpty || _isSubmitting
                                  ? null
                                  : _finishToReview,
                              child: Text(
                                l10n.weighingFinishButton,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  final ValueChanged<String> onKeyTap;

  const _NumericKeypad({required this.onKeyTap});

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    [',', '0', 'BACK'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final row in _rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 58,
                      child: OutlinedButton(
                        key: Key('keypad_${row[i]}'),
                        onPressed: () => onKeyTap(row[i]),
                        child: row[i] == 'BACK'
                            ? const Icon(Icons.backspace_outlined)
                            : Text(
                                row[i],
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
