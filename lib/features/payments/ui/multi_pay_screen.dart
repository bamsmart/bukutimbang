import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Arguments for navigating to [MultiPayScreen].
class MultiPayArgs {
  final String businessId;
  final String memberId;

  const MultiPayArgs({
    required this.businessId,
    required this.memberId,
  });
}

/// Multi-receipt lump-sum payment screen (`UC-11-T5`, K4).
class MultiPayScreen extends ConsumerStatefulWidget {
  final String businessId;
  final String memberId;

  const MultiPayScreen({
    super.key,
    required this.businessId,
    required this.memberId,
  });

  @override
  ConsumerState<MultiPayScreen> createState() => _MultiPayScreenState();
}

class _MultiPayScreenState extends ConsumerState<MultiPayScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  List<MultiReceiptTarget> _unpaid = const [];
  final Set<String> _selectedIds = {};
  LedgerSource _source = LedgerSource.cash;
  OverpaymentAction _overpaymentAction = OverpaymentAction.deposit;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final list = await ref
        .read(paymentRepositoryProvider)
        .listMemberUnpaidReceipts(
          businessId: widget.businessId,
          memberId: widget.memberId,
        );
    if (!mounted) return;
    setState(() {
      _unpaid = list;
      _selectedIds
        ..clear()
        ..addAll(list.map((e) => e.receiptId));
      final total = list.fold<int>(0, (s, e) => s + e.remainingBillRupiah);
      _amountController.text = total > 0 ? total.toString() : '';
      _loading = false;
    });
  }

  int _parseAmount() {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider);
    final amount = _parseAmount();
    if (session == null || _selectedIds.isEmpty || amount <= 0 || _busy) return;

    setState(() => _busy = true);
    try {
      await ref.read(paymentRepositoryProvider).payMultipleReceipts(
        businessId: widget.businessId,
        memberId: widget.memberId,
        receiptIds: _selectedIds.toList(),
        cashOrTransferRupiah: amount,
        cashSource: _source,
        overpaymentAction: _overpaymentAction,
        receiverOrNote: _noteController.text,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      ref.invalidate(collectorHomeDataProvider);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.paymentSavedSuccess)),
      );
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final amount = _parseAmount();
    final selectedTargets = _unpaid
        .where((t) => _selectedIds.contains(t.receiptId))
        .toList();
    final selectedTotal = selectedTargets.fold<int>(
      0,
      (s, t) => s + t.remainingBillRupiah,
    );
    final excess = amount > selectedTotal ? amount - selectedTotal : 0;

    return Scaffold(
      key: const Key('multi_pay_screen'),
      appBar: AppBar(title: Text(l10n.paymentMultiScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _unpaid.isEmpty
                ? Center(child: Text(l10n.paymentMultiEmpty))
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppTheme.screenPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final item in _unpaid)
                                CheckboxListTile(
                                  key: Key('multi_pay_check_${item.receiptId}'),
                                  value: _selectedIds.contains(item.receiptId),
                                  onChanged: (checked) {
                                    setState(() {
                                      if (checked ?? false) {
                                        _selectedIds.add(item.receiptId);
                                      } else {
                                        _selectedIds.remove(item.receiptId);
                                      }
                                    });
                                  },
                                  title: Text(
                                    '${item.receiptNumber} • ${item.sessionDateYmd}',
                                    style: theme.textTheme.bodyLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  subtitle: Text(
                                    formatRupiah(item.remainingBillRupiah),
                                  ),
                                ),
                              const SizedBox(height: 12),
                              SegmentedButton<LedgerSource>(
                                segments: [
                                  ButtonSegment(
                                    value: LedgerSource.cash,
                                    label: Text(l10n.debtPaySourceCash),
                                  ),
                                  ButtonSegment(
                                    value: LedgerSource.transfer,
                                    label: Text(l10n.debtPaySourceTransfer),
                                  ),
                                ],
                                selected: {_source},
                                onSelectionChanged: (s) =>
                                    setState(() => _source = s.first),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('multi_pay_amount_field'),
                                controller: _amountController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: l10n.paymentMultiAmountLabel,
                                  filled: true,
                                  fillColor: AppTheme.surfaceColor,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('multi_pay_note_field'),
                                controller: _noteController,
                                decoration: InputDecoration(
                                  labelText: l10n.paymentReceiverNoteLabel,
                                  filled: true,
                                  fillColor: AppTheme.surfaceColor,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              if (excess > 0) ...[
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    ChoiceChip(
                                      label: Text(
                                        l10n.paymentOverpaymentToDeposit,
                                      ),
                                      selected:
                                          _overpaymentAction ==
                                          OverpaymentAction.deposit,
                                      onSelected: (_) => setState(
                                        () => _overpaymentAction =
                                            OverpaymentAction.deposit,
                                      ),
                                    ),
                                    ChoiceChip(
                                      label: Text(
                                        l10n.paymentOverpaymentToDebt,
                                      ),
                                      selected:
                                          _overpaymentAction ==
                                          OverpaymentAction.memberDebt,
                                      onSelected: (_) => setState(
                                        () => _overpaymentAction =
                                            OverpaymentAction.memberDebt,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppTheme.screenPadding),
                        child: FilledButton(
                          key: const Key('multi_pay_submit_button'),
                          onPressed:
                              !_busy && _selectedIds.isNotEmpty && amount > 0
                                  ? _submit
                                  : null,
                          child: Text(l10n.paymentMultiSubmitButton),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
