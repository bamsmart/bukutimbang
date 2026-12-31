import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/correction.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _CorrectionMode { fix, cancelOnly }

/// Screen for correcting or cancelling a locked / price-pending receipt with a
/// mandatory reason (`UC-13-T2`).
class ReceiptCorrectionScreen extends ConsumerStatefulWidget {
  final String receiptId;

  const ReceiptCorrectionScreen({
    super.key,
    required this.receiptId,
  });

  @override
  ConsumerState<ReceiptCorrectionScreen> createState() =>
      _ReceiptCorrectionScreenState();
}

class _ReceiptCorrectionScreenState
    extends ConsumerState<ReceiptCorrectionScreen> {
  final _reasonController = TextEditingController();
  final _priceByQuality = <String, TextEditingController>{};
  final _qualityNames = <String, String>{};
  final _weightByItem = <String, TextEditingController>{};

  List<Member> _members = const [];
  String? _memberId;
  String? _error;

  ReceiptDetail? _detail;
  _CorrectionMode _mode = _CorrectionMode.fix;
  bool _loading = true;
  bool _busy = false;
  bool _attemptedSubmit = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    for (final c in [..._priceByQuality.values, ..._weightByItem.values]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final detail = await ref
        .read(receiptRepositoryProvider)
        .getReceiptDetail(widget.receiptId);
    var members = const <Member>[];
    if (detail != null) {
      try {
        members = await ref
            .read(memberRepositoryProvider)
            .listMembers(businessId: detail.receipt.businessId);
      } catch (_) {
        // Weights and prices can still be corrected without the member list.
      }
    }
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _memberId = detail?.receipt.memberId;
      _members = members
          .where((m) => m.isActive || m.id == detail?.receipt.memberId)
          .toList(growable: false);
      _loading = false;
      for (final line in detail?.lines ?? const <ReceiptWeighingLine>[]) {
        final id = line.item.qualityId;
        _weightByItem[line.item.id] = TextEditingController(
          text: formatKg(line.item.brutoGram, withUnit: false),
        );
        _qualityNames[id] = line.qualityName;
        _priceByQuality.putIfAbsent(
          id,
          () => TextEditingController(
            text: line.item.pricePerKg?.toString() ?? '',
          ),
        );
      }
    });
  }

  /// Prices that differ from the receipt, or null while a field is empty or
  /// zero. Unchanged ones are left out so a special price on one weighing
  /// survives.
  Map<String, int>? _changedPrices() {
    final changed = <String, int>{};
    for (final entry in _priceByQuality.entries) {
      final price = int.tryParse(entry.value.text) ?? 0;
      if (price <= 0) return null;
      final old = _detail?.lines
          .firstWhere((l) => l.item.qualityId == entry.key)
          .item
          .pricePerKg;
      if (price != old) changed[entry.key] = price;
    }
    return changed;
  }

  /// Gross weights that differ from the receipt, or null while one is invalid.
  Map<String, int>? _changedWeights() {
    final changed = <String, int>{};
    for (final line in _detail?.lines ?? const <ReceiptWeighingLine>[]) {
      final gram = parseKgToGram(_weightByItem[line.item.id]?.text ?? '') ?? 0;
      if (gram <= 0) return null;
      if (gram != line.item.brutoGram) changed[line.item.id] = gram;
    }
    return changed;
  }

  Future<void> _submit() async {
    setState(() => _attemptedSubmit = true);
    final reason = _reasonController.text.trim();
    final detail = _detail;
    final session = ref.read(sessionControllerProvider);
    if (reason.isEmpty || detail == null || session == null || _busy) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(receiptRepositoryProvider);
      if (_mode == _CorrectionMode.cancelOnly) {
        await repo.cancelReceiptOnly(
          receiptId: detail.receipt.id,
          reason: reason,
          actorAccountId: session.accountId,
          deviceCode: session.deviceCode,
        );
        ref.invalidate(collectorHomeDataProvider);
        if (!mounted) return;
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.correctionCancelSuccess)),
        );
        Navigator.of(context).pop(true);
      } else {
        final prices = _changedPrices();
        final weights = _changedWeights();
        if (prices == null || weights == null) return;
        final l10nNow = AppLocalizations.of(context)!;
        if (prices.isEmpty &&
            weights.isEmpty &&
            _memberId == detail.receipt.memberId) {
          setState(() => _error = l10nNow.correctionNothingChangedError);
          return;
        }
        await repo.correctReceipt(
          receiptId: detail.receipt.id,
          reason: reason,
          newMemberId: _memberId,
          newBrutoGramByItemId: weights,
          newPricePerKgByQualityId: prices,
          actorAccountId: session.accountId,
          deviceCode: session.deviceCode,
        );
        ref.invalidate(collectorHomeDataProvider);
        if (!mounted) return;
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.correctionSuccess)),
        );
        Navigator.of(context).pop(true);
      }
    } on DuplicateCorrectionException {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      setState(() => _error = l10n.correctionAlreadyCorrectedError);
    } on ArgumentError {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      setState(() => _error = l10n.correctionFailedError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final detail = _detail;
    final reasonEmpty = _reasonController.text.trim().isEmpty;
    final fieldsValid = _changedPrices() != null && _changedWeights() != null;
    final canSubmit =
        !_busy &&
        !reasonEmpty &&
        (_mode == _CorrectionMode.cancelOnly || fieldsValid);

    return Scaffold(
      key: const Key('receipt_correction_screen'),
      appBar: AppBar(title: Text(l10n.correctionScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : detail == null
                ? Center(child: Text(l10n.receiptNotFound))
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppTheme.screenPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Card(
                                margin: EdgeInsets.zero,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${detail.memberName} • ${detail.receipt.number}',
                                        style: theme.textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${formatKg(detail.receipt.totalNettoGram)} • ${detail.receipt.totalValueRupiah != null ? formatRupiah(detail.receipt.totalValueRupiah!) : l10n.receiptPricePendingText}',
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppTheme.cardGap),
                              SegmentedButton<_CorrectionMode>(
                                key: const Key('correction_mode_selector'),
                                segments: [
                                  ButtonSegment(
                                    value: _CorrectionMode.fix,
                                    label: Text(l10n.correctionModeFix),
                                  ),
                                  ButtonSegment(
                                    value: _CorrectionMode.cancelOnly,
                                    label: Text(l10n.correctionModeCancelOnly),
                                  ),
                                ],
                                selected: {_mode},
                                onSelectionChanged: (s) =>
                                    setState(() => _mode = s.first),
                              ),
                              const SizedBox(height: AppTheme.cardGap),
                              TextField(
                                key: const Key('correction_reason_field'),
                                controller: _reasonController,
                                maxLines: 2,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: l10n.correctionReasonLabel,
                                  hintText: l10n.correctionReasonHint,
                                  errorText: _attemptedSubmit && reasonEmpty
                                      ? l10n.correctionReasonRequiredError
                                      : null,
                                  filled: true,
                                  fillColor: AppTheme.surfaceColor,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              if (_mode == _CorrectionMode.fix) ...[
                                if (_members.length > 1) ...[
                                  const SizedBox(height: AppTheme.cardGap),
                                  DropdownButtonFormField<String>(
                                    key: const Key('correction_member_field'),
                                    initialValue: _memberId,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: l10n.correctionNewMemberLabel,
                                      filled: true,
                                      fillColor: AppTheme.surfaceColor,
                                    ),
                                    items: [
                                      for (final m in _members)
                                        DropdownMenuItem(
                                          value: m.id,
                                          child: Text(
                                            m.nickname == null
                                                ? m.name
                                                : '${m.name} (${m.nickname})',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                    onChanged: (id) => setState(() {
                                      _memberId = id;
                                      _error = null;
                                    }),
                                  ),
                                  if (_memberId != detail.receipt.memberId) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      l10n.correctionMemberChangedNote(
                                        detail.memberName,
                                      ),
                                      key: const Key(
                                        'correction_member_changed_note',
                                      ),
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ],
                                ],
                                const SizedBox(height: AppTheme.cardGap),
                                Text(
                                  l10n.correctionWeightSectionTitle,
                                  style: theme.textTheme.titleMedium,
                                ),
                                for (final line in detail.lines) ...[
                                  const SizedBox(height: 8),
                                  TextField(
                                    key: Key(
                                      'correction_weight_field_${line.item.id}',
                                    ),
                                    controller: _weightByItem[line.item.id],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    onChanged: (_) =>
                                        setState(() => _error = null),
                                    decoration: InputDecoration(
                                      labelText: l10n.correctionWeightFieldLabel(
                                        line.item.sequence,
                                        line.qualityName,
                                      ),
                                      suffixText: 'kg',
                                      filled: true,
                                      fillColor: AppTheme.surfaceColor,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ],
                                for (final (i, id)
                                    in _priceByQuality.keys.indexed) ...[
                                  const SizedBox(height: AppTheme.cardGap),
                                  TextField(
                                    key: i == 0
                                        ? const Key('correction_price_field')
                                        : Key('correction_price_field_$id'),
                                    controller: _priceByQuality[id],
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    onChanged: (_) => setState(() {}),
                                    decoration: InputDecoration(
                                      labelText: _priceByQuality.length == 1
                                          ? l10n.correctionNewPriceLabel
                                          : l10n.correctionNewPriceForQualityLabel(
                                              _qualityNames[id] ?? id,
                                            ),
                                      filled: true,
                                      fillColor: AppTheme.surfaceColor,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: AppTheme.cardGap),
                                Text(
                                  _error!,
                                  key: const Key('correction_error_text'),
                                  style: const TextStyle(
                                    color: AppTheme.errorColor,
                                    fontWeight: FontWeight.w600,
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
                          key: const Key('correction_submit_button'),
                          onPressed: canSubmit ? _submit : null,
                          child: Text(
                            _mode == _CorrectionMode.cancelOnly
                                ? l10n.correctionSubmitCancelButton
                                : l10n.correctionSubmitFixButton,
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
