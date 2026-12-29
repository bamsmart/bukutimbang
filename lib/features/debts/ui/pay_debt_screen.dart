import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_cards.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Form screen to record a cash/transfer debt installment (`UC-10-T2`).
///
/// Explicitly handles payments exceeding the current debt balance: the
/// collector either rejects/adjusts the figure OR explicitly opts to store the
/// excess as `titipan`.
class PayDebtScreen extends ConsumerStatefulWidget {
  final String businessId;
  final String memberId;

  const PayDebtScreen({
    super.key,
    required this.businessId,
    required this.memberId,
  });

  @override
  ConsumerState<PayDebtScreen> createState() => _PayDebtScreenState();
}

class _PayDebtScreenState extends ConsumerState<PayDebtScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  int _currentDebt = 0;
  LedgerSource _source = LedgerSource.cash;
  InstallmentExcessAction _excessAction = InstallmentExcessAction.reject;
  String? _errorText;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadBalance();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadBalance() async {
    final balance = await ref.read(debtRepositoryProvider).getDebtBalance(
      businessId: widget.businessId,
      memberId: widget.memberId,
    );
    if (!mounted) return;
    setState(() {
      _currentDebt = balance;
      _loading = false;
    });
  }

  int? _parseRupiah(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _saving) return;

    final l10n = AppLocalizations.of(context)!;
    final amount = _parseRupiah(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _errorText = l10n.debtAmountInvalidError);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      await ref.read(debtRepositoryProvider).recordInstallment(
        businessId: widget.businessId,
        memberId: widget.memberId,
        paymentAmountRupiah: amount,
        source: _source,
        excessAction: _excessAction,
        note: _noteController.text,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.debtPaySuccessMessage)),
      );
      await Navigator.of(context).maybePop(true);
    } on InstallmentExceedsDebtException {
      if (!mounted) return;
      setState(() {
        _errorText = l10n.debtPayExceedsWarning(formatRupiah(_currentDebt));
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final enteredAmount = _parseRupiah(_amountController.text) ?? 0;
    final effectiveDebt = _currentDebt > 0 ? _currentDebt : 0;
    final excess = enteredAmount > effectiveDebt
        ? enteredAmount - effectiveDebt
        : 0;

    return Scaffold(
      key: const Key('pay_debt_screen'),
      appBar: AppBar(title: Text(l10n.debtPayScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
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
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    l10n.debtBalanceLabel,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  Text(
                                    formatRupiah(_currentDebt),
                                    key: const Key('pay_debt_current_balance'),
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('pay_debt_amount_field'),
                            controller: _amountController,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() => _errorText = null),
                            decoration: InputDecoration(
                              labelText: l10n.debtPayAmountLabel,
                              errorText: _errorText,
                              filled: true,
                              fillColor: AppTheme.surfaceColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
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
                          if (excess > 0) ...[
                            const SizedBox(height: 14),
                            AppSurfaceCard(
                              key: const Key('pay_debt_excess_warning'),
                              padding: const EdgeInsets.all(14),
                              backgroundColor: AppTheme.warningBackgroundColor,
                              borderColor: AppTheme.warningTextColor.withValues(
                                alpha: 0.2,
                              ),
                              borderRadius: 14,
                              shadows: const [],
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    l10n.debtPayExceedsWarning(
                                      formatRupiah(effectiveDebt),
                                    ),
                                    style: const TextStyle(
                                      color: AppTheme.warningTextColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  RadioGroup<InstallmentExcessAction>(
                                    groupValue: _excessAction,
                                    onChanged: (v) {
                                      if (v != null) {
                                        setState(() {
                                          _excessAction = v;
                                          _errorText = null;
                                        });
                                      }
                                    },
                                    child: Column(
                                      children: [
                                        RadioListTile<InstallmentExcessAction>(
                                          key: const Key(
                                            'pay_debt_excess_reject',
                                          ),
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(
                                            l10n.debtPayRejectExcessOption,
                                          ),
                                          value: InstallmentExcessAction.reject,
                                        ),
                                        RadioListTile<InstallmentExcessAction>(
                                          key: const Key(
                                            'pay_debt_excess_deposit',
                                          ),
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(
                                            l10n.debtPayStoreAsDepositOption(
                                              formatRupiah(excess),
                                            ),
                                          ),
                                          value: InstallmentExcessAction
                                              .storeAsDeposit,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('pay_debt_note_field'),
                            controller: _noteController,
                            maxLines: 2,
                            decoration: InputDecoration(
                              labelText: l10n.debtNoteFieldLabel,
                              filled: true,
                              fillColor: AppTheme.surfaceColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppTheme.screenPadding),
                    child: FilledButton(
                      key: const Key('pay_debt_submit_button'),
                      onPressed: _saving ? null : _submit,
                      child: Text(l10n.debtPaySubmitButton),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
