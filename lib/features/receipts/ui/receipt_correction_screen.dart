import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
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
    for (final c in _priceByQuality.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final detail = await ref
        .read(receiptRepositoryProvider)
        .getReceiptDetail(widget.receiptId);
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _loading = false;
      for (final line in detail?.lines ?? const <ReceiptWeighingLine>[]) {
        final id = line.item.qualityId;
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

  /// Prices to apply, or null while a field is empty or zero. When only some
  /// changed, the rest are left out so a special price on one weighing survives.
  Map<String, int>? _newPrices() {
    final all = <String, int>{};
    final changed = <String, int>{};
    for (final entry in _priceByQuality.entries) {
      final price = int.tryParse(entry.value.text) ?? 0;
      if (price <= 0) return null;
      final old = _detail?.lines
          .firstWhere((l) => l.item.qualityId == entry.key)
          .item
          .pricePerKg;
      all[entry.key] = price;
      if (price != old) changed[entry.key] = price;
    }
    return changed.isEmpty ? all : changed;
  }

  Future<void> _submit() async {
    setState(() => _attemptedSubmit = true);
    final reason = _reasonController.text.trim();
    final detail = _detail;
    final session = ref.read(sessionControllerProvider);
    if (reason.isEmpty || detail == null || session == null || _busy) return;

    setState(() => _busy = true);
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
        final prices = _newPrices();
        if (prices == null || prices.isEmpty) return;
        await repo.correctMultipleReceipts(
          businessId: detail.receipt.businessId,
          receiptIds: [detail.receipt.id],
          reason: reason,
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
    final hasNewPrice = _newPrices()?.isNotEmpty ?? false;
    final canSubmit =
        !_busy &&
        !reasonEmpty &&
        (_mode == _CorrectionMode.cancelOnly || hasNewPrice);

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
                              if (_mode == _CorrectionMode.fix)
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
