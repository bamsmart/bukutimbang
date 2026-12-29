import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/price_pending.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lists all `harga_menyusul` receipts and lets the collector fill prices per
/// quality for one or many receipts at once (`UC-12-T2`, `T4`).
///
/// Strictly displays "Menunggu harga" and NEVER displays `Rp0` for pending
/// receipts.
class PricePendingListScreen extends ConsumerStatefulWidget {
  final String businessId;

  const PricePendingListScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<PricePendingListScreen> createState() =>
      _PricePendingListScreenState();
}

class _PricePendingListScreenState
    extends ConsumerState<PricePendingListScreen> {
  List<PendingPriceReceiptSummary> _pending = const [];
  final Set<String> _selectedReceiptIds = {};
  final Map<String, TextEditingController> _priceControllers = {};
  final Map<String, String> _qualityNames = {};
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _priceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final list = await ref
        .read(receiptRepositoryProvider)
        .listPricePendingReceipts(widget.businessId);
    if (!mounted) return;
    setState(() {
      _pending = list;
      _selectedReceiptIds
        ..clear()
        ..addAll(list.map((e) => e.receiptId));
      _qualityNames.clear();
      for (final r in list) {
        for (final item in r.items) {
          if (item.existingPricePerKg == null) {
            _qualityNames[item.qualityId] = item.qualityName.isNotEmpty
                ? item.qualityName
                : item.qualityId;
            _priceControllers.putIfAbsent(
              item.qualityId,
              TextEditingController.new,
            );
          }
        }
      }
      _loading = false;
    });
  }

  Map<String, int> _readSuppliedPrices() {
    final map = <String, int>{};
    for (final entry in _priceControllers.entries) {
      final digits = entry.value.text.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.isEmpty) continue;
      final parsed = int.tryParse(digits);
      if (parsed != null && parsed > 0) {
        map[entry.key] = parsed;
      }
    }
    return map;
  }

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider);
    final prices = _readSuppliedPrices();
    if (session == null ||
        _selectedReceiptIds.isEmpty ||
        prices.isEmpty ||
        _busy) {
      return;
    }

    setState(() => _busy = true);
    try {
      final outcomes = await ref
          .read(receiptRepositoryProvider)
          .fillPendingPrices(
            businessId: widget.businessId,
            receiptIds: _selectedReceiptIds.toList(),
            pricePerKgByQualityId: prices,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      final lockedCount = outcomes.where((o) => o.becomesLocked).length;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.pricePendingFillSuccess(lockedCount))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final prices = _readSuppliedPrices();

    return Scaffold(
      key: const Key('price_pending_list_screen'),
      appBar: AppBar(title: Text(l10n.pricePendingListTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _pending.isEmpty
                ? Center(child: Text(l10n.pricePendingEmpty))
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppTheme.screenPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // ── Per-quality price inputs ─────────────────
                              Card(
                                margin: EdgeInsets.zero,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        l10n.pricePendingFillSectionTitle,
                                        style: theme.textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 12),
                                      for (final entry
                                          in _qualityNames.entries) ...[
                                        TextField(
                                          key: Key(
                                            'pending_price_field_${entry.key}',
                                          ),
                                          controller:
                                              _priceControllers[entry.key],
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          onChanged: (_) => setState(() {}),
                                          decoration: InputDecoration(
                                            labelText: l10n
                                                .pricePendingPriceFieldLabel(
                                                  entry.value,
                                                ),
                                            filled: true,
                                            fillColor: AppTheme.backgroundColor,
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppTheme.cardGap),

                              // ── Receipt list & live previews ─────────────
                              for (final receipt in _pending) ...[
                                Builder(
                                  builder: (context) {
                                    final preview = evaluatePriceFillForReceipt(
                                      receipt: receipt,
                                      pricePerKgByQualityId: prices,
                                    );
                                    return Card(
                                      key: Key(
                                        'pending_receipt_card_${receipt.receiptId}',
                                      ),
                                      margin: const EdgeInsets.only(
                                        bottom: AppTheme.cardGap,
                                      ),
                                      child: CheckboxListTile(
                                        key: Key(
                                          'pending_receipt_check_${receipt.receiptId}',
                                        ),
                                        value: _selectedReceiptIds.contains(
                                          receipt.receiptId,
                                        ),
                                        onChanged: (checked) {
                                          setState(() {
                                            if (checked ?? false) {
                                              _selectedReceiptIds.add(
                                                receipt.receiptId,
                                              );
                                            } else {
                                              _selectedReceiptIds.remove(
                                                receipt.receiptId,
                                              );
                                            }
                                          });
                                        },
                                        title: Text(
                                          '${receipt.memberName} • ${receipt.number}',
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        subtitle: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${formatKg(receipt.totalNettoGram)} • ${preview.totalValueRupiah != null ? formatRupiah(preview.totalValueRupiah!) : l10n.receiptPricePendingText}',
                                              key: Key(
                                                'pending_receipt_value_${receipt.receiptId}',
                                              ),
                                            ),
                                            if (receipt.advancePaidRupiah > 0)
                                              Text(
                                                l10n.pricePendingAdvancePaidLabel(
                                                  formatRupiah(
                                                    receipt.advancePaidRupiah,
                                                  ),
                                                ),
                                              ),
                                            if (!preview.becomesLocked &&
                                                prices.isNotEmpty)
                                              Text(
                                                l10n.pricePendingStillWaiting,
                                                style: const TextStyle(
                                                  color:
                                                      AppTheme.warningTextColor,
                                                ),
                                              )
                                            else if (preview.isOverpaid)
                                              Text(
                                                l10n.pricePendingOverpaidPreview(
                                                  formatRupiah(
                                                    preview.overpaidRupiah,
                                                  ),
                                                ),
                                                style: const TextStyle(
                                                  color: AppTheme.errorColor,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              )
                                            else if (preview.becomesLocked &&
                                                preview.remainingBillRupiah !=
                                                    null)
                                              Text(
                                                l10n.pricePendingRemainingPreview(
                                                  formatRupiah(
                                                    preview
                                                        .remainingBillRupiah!,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppTheme.screenPadding),
                        child: FilledButton(
                          key: const Key('pending_price_submit_button'),
                          onPressed:
                              !_busy &&
                                      _selectedReceiptIds.isNotEmpty &&
                                      prices.isNotEmpty
                                  ? _submit
                                  : null,
                          child: Text(l10n.pricePendingSubmitButton),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
