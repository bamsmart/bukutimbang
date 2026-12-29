import 'dart:math';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _RoundingMode { none, down, up }

/// Pay single locked receipt screen (`UC-11-T3`), styled after
/// `docs/desain/layar/V2-Bayar.dc.html`.
class PayReceiptScreen extends ConsumerStatefulWidget {
  final String receiptId;

  const PayReceiptScreen({
    super.key,
    required this.receiptId,
  });

  @override
  ConsumerState<PayReceiptScreen> createState() => _PayReceiptScreenState();
}

class _PayReceiptScreenState extends ConsumerState<PayReceiptScreen> {
  final _debtController = TextEditingController(text: '0');
  final _depositController = TextEditingController(text: '0');
  final _cashController = TextEditingController(text: '0');
  final _roundingController = TextEditingController(text: '0');
  final _noteController = TextEditingController();

  ReceiptPaymentSummary? _summary;
  bool _loading = true;
  bool _busy = false;
  LedgerSource _cashSource = LedgerSource.cash;
  _RoundingMode _roundingMode = _RoundingMode.none;
  OverpaymentAction _overpaymentAction = OverpaymentAction.deposit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debtController.dispose();
    _depositController.dispose();
    _cashController.dispose();
    _roundingController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final summary = await ref
        .read(paymentRepositoryProvider)
        .getReceiptPaymentSummary(widget.receiptId);
    if (!mounted) return;
    setState(() {
      _summary = summary;
      _loading = false;
      if (summary != null) {
        // Respect UC-10 K3: auto-suggest 0 when debt is disputed or frozen.
        final suggestedDebt = summary.memberDebtState == DebtState.normal
            ? summary.maxDebtDeductionRupiah
            : 0;
        _debtController.text = suggestedDebt.toString();
        final remAfterDebt = max(0, summary.remainingBillRupiah - suggestedDebt);
        _depositController.text = '0';
        _cashController.text = remAfterDebt.toString();
      }
    });
  }

  int _parseInt(TextEditingController controller) {
    final digits = controller.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 0;
    return int.tryParse(digits) ?? 0;
  }

  void _selectDebtPreset(int amount) {
    final summary = _summary;
    if (summary == null) return;
    setState(() {
      _debtController.text = amount.toString();
      final deposit = _parseInt(_depositController);
      final rem = max(0, summary.remainingBillRupiah - amount - deposit);
      _cashController.text = rem.toString();
    });
  }

  Future<void> _submit() async {
    final summary = _summary;
    final session = ref.read(sessionControllerProvider);
    if (summary == null || session == null || _busy) return;

    final debtCut = _parseInt(_debtController);
    final depositUsed = _parseInt(_depositController);
    final cash = _parseInt(_cashController);
    final roundAmount = _roundingMode == _RoundingMode.none
        ? 0
        : _parseInt(_roundingController);
    final roundDown = _roundingMode == _RoundingMode.down ? roundAmount : 0;
    final roundUp = _roundingMode == _RoundingMode.up ? roundAmount : 0;

    setState(() => _busy = true);
    try {
      await ref.read(paymentRepositoryProvider).payReceipt(
        receiptId: summary.receiptId,
        debtDeductionRupiah: debtCut,
        depositUsedRupiah: depositUsed,
        cashOrTransferRupiah: cash,
        cashSource: _cashSource,
        roundingDownRupiah: roundDown,
        roundingUpRupiah: roundUp,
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
    final summary = _summary;

    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (summary == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.receiptNotFound)),
      );
    }

    final debtCut = _parseInt(_debtController);
    final depositUsed = _parseInt(_depositController);
    final cash = _parseInt(_cashController);
    final roundAmt = _roundingMode == _RoundingMode.none
        ? 0
        : _parseInt(_roundingController);
    final roundDown = _roundingMode == _RoundingMode.down ? roundAmt : 0;
    final roundUp = _roundingMode == _RoundingMode.up ? roundAmt : 0;

    final debtExceeds = debtCut > summary.maxDebtDeductionRupiah;
    final maxDeposit = min(
      summary.memberDepositBalanceRupiah,
      max(0, summary.remainingBillRupiah - debtCut),
    );
    final depositExceeds = depositUsed > maxDeposit;
    final roundingExceeds = roundAmt > maxPaymentRoundingRupiah;

    final effectiveBill =
        summary.remainingBillRupiah -
        debtCut -
        depositUsed -
        roundDown +
        roundUp;
    final excess = cash > effectiveBill ? cash - effectiveBill : 0;
    final hasAnyAmount =
        debtCut > 0 || depositUsed > 0 || cash > 0 || roundAmt > 0;
    final canSubmit =
        !_busy &&
        summary.remainingBillRupiah > 0 &&
        hasAnyAmount &&
        !debtExceeds &&
        !depositExceeds &&
        !roundingExceeds &&
        effectiveBill >= 0;

    final remainingDebtAfter = max(0, summary.memberDebtBalanceRupiah - debtCut);

    return Scaffold(
      key: const Key('pay_receipt_screen'),
      appBar: AppBar(
        title: Text(l10n.paymentScreenTitle(summary.memberName)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Summary info card ────────────────────────────────
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              l10n.paymentReceiptMeta(
                                formatKg(summary.totalNettoGram),
                                summary.totalValueRupiah != null
                                    ? formatRupiah(summary.totalValueRupiah!)
                                    : l10n.receiptPricePendingText,
                              ),
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 10),
                            _InfoRow(
                              label: l10n.paymentRemainingBillLabel,
                              value: formatRupiah(summary.remainingBillRupiah),
                              valueKey: const Key('pay_remaining_bill'),
                            ),
                            _InfoRow(
                              label: l10n.paymentMemberDebtLabel,
                              value: formatRupiah(summary.memberDebtBalanceRupiah),
                              valueKey: const Key('pay_member_debt'),
                            ),
                            if (summary.memberDepositBalanceRupiah > 0)
                              _InfoRow(
                                label: l10n.paymentMemberDepositLabel,
                                value: formatRupiah(
                                  summary.memberDepositBalanceRupiah,
                                ),
                                valueKey: const Key('pay_member_deposit'),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    // ── Debt deduction section (R6) ──────────────────────
                    if (summary.memberDebtBalanceRupiah > 0) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.paymentDebtDeductionQuestion,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                l10n.paymentDebtDeductionLimitHint(
                                  formatRupiah(summary.maxDebtDeductionRupiah),
                                ),
                                key: const Key('pay_debt_limit_hint'),
                                style: theme.textTheme.bodyMedium,
                              ),
                              if (summary.ownerSharesTotalRupiah > 0) ...[
                                const SizedBox(height: 6),
                                Text(
                                  l10n.paymentDebtDeductionOwnerShareNote,
                                  key: const Key('pay_owner_share_note'),
                                  style: const TextStyle(
                                    color: AppTheme.warningTextColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (summary.memberDebtState != DebtState.normal) ...[
                                const SizedBox(height: 6),
                                Text(
                                  l10n.paymentDebtDeductionNotOffered(
                                    summary.memberDebtState.dbValue,
                                  ),
                                  key: const Key('pay_debt_state_note'),
                                  style: const TextStyle(
                                    color: AppTheme.warningTextColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ChoiceChip(
                                    key: const Key('pay_debt_preset_zero'),
                                    label: Text(l10n.paymentDebtDeductionNoneOption),
                                    selected: debtCut == 0,
                                    onSelected: (_) => _selectDebtPreset(0),
                                  ),
                                  if (summary.maxDebtDeductionRupiah > 0)
                                    ChoiceChip(
                                      key: const Key('pay_debt_preset_max'),
                                      label: Text(
                                        '${l10n.paymentDebtDeductionMaxOption} (${formatRupiah(summary.maxDebtDeductionRupiah)})',
                                      ),
                                      selected:
                                          debtCut == summary.maxDebtDeductionRupiah,
                                      onSelected: (_) => _selectDebtPreset(
                                        summary.maxDebtDeductionRupiah,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                key: const Key('pay_debt_field'),
                                controller: _debtController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: l10n.paymentDebtDeductionFieldLabel,
                                  errorText: debtExceeds
                                      ? l10n.paymentDebtDeductionExceedsError(
                                          formatRupiah(
                                            summary.maxDebtDeductionRupiah,
                                          ),
                                        )
                                      : null,
                                  filled: true,
                                  fillColor: AppTheme.backgroundColor,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],

                    // ── Deposit section ──────────────────────────────────
                    if (summary.memberDepositBalanceRupiah > 0) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: TextField(
                            key: const Key('pay_deposit_field'),
                            controller: _depositController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: l10n.paymentUseDepositLabel,
                              errorText: depositExceeds
                                  ? l10n.paymentUseDepositExceedsError
                                  : null,
                              filled: true,
                              fillColor: AppTheme.backgroundColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],

                    // ── Cash / transfer & rounding ───────────────────────
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<LedgerSource>(
                              key: const Key('pay_source_selector'),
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
                              selected: {_cashSource},
                              onSelectionChanged: (s) =>
                                  setState(() => _cashSource = s.first),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              key: const Key('pay_cash_field'),
                              controller: _cashController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: l10n.paymentCashAmountLabel,
                                filled: true,
                                fillColor: AppTheme.backgroundColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              l10n.paymentRoundingSectionLabel,
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              children: [
                                ChoiceChip(
                                  key: const Key('pay_round_none'),
                                  label: Text(l10n.paymentRoundingNone),
                                  selected: _roundingMode == _RoundingMode.none,
                                  onSelected: (_) => setState(() {
                                    _roundingMode = _RoundingMode.none;
                                    _roundingController.text = '0';
                                  }),
                                ),
                                ChoiceChip(
                                  key: const Key('pay_round_down'),
                                  label: Text(l10n.paymentRoundingDown),
                                  selected: _roundingMode == _RoundingMode.down,
                                  onSelected: (_) => setState(
                                    () => _roundingMode = _RoundingMode.down,
                                  ),
                                ),
                                ChoiceChip(
                                  key: const Key('pay_round_up'),
                                  label: Text(l10n.paymentRoundingUp),
                                  selected: _roundingMode == _RoundingMode.up,
                                  onSelected: (_) => setState(
                                    () => _roundingMode = _RoundingMode.up,
                                  ),
                                ),
                              ],
                            ),
                            if (_roundingMode != _RoundingMode.none) ...[
                              const SizedBox(height: 10),
                              TextField(
                                key: const Key('pay_rounding_field'),
                                controller: _roundingController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  labelText: l10n.paymentRoundingAmountLabel,
                                  errorText: roundingExceeds
                                      ? l10n.paymentRoundingExceedsError
                                      : null,
                                  filled: true,
                                  fillColor: AppTheme.backgroundColor,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            TextField(
                              key: const Key('pay_note_field'),
                              controller: _noteController,
                              decoration: InputDecoration(
                                labelText: l10n.paymentReceiverNoteLabel,
                                hintText: l10n.paymentReceiverNoteHint,
                                filled: true,
                                fillColor: AppTheme.backgroundColor,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // ── Overpayment choice ───────────────────────────────
                    if (excess > 0) ...[
                      const SizedBox(height: AppTheme.cardGap),
                      Card(
                        key: const Key('pay_overpayment_card'),
                        color: AppTheme.warningBackgroundColor,
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                l10n.paymentOverpaymentTitle(
                                  formatRupiah(excess),
                                ),
                                style: const TextStyle(
                                  color: AppTheme.warningTextColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ChoiceChip(
                                    key: const Key('pay_overpay_deposit'),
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
                                    key: const Key('pay_overpay_debt'),
                                    label: Text(l10n.paymentOverpaymentToDebt),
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
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: AppTheme.cardGap),
                    // ── Dark green handover hero card ────────────────────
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
                            l10n.paymentHandoverHeroLabel(summary.memberName),
                            style: const TextStyle(
                              color: AppTheme.onDarkGreenMutedColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              formatRupiah(cash),
                              key: const Key('pay_hero_cash_amount'),
                              style: const TextStyle(
                                color: AppTheme.highlightAccentColor,
                                fontSize: 40,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l10n.paymentRemainingDebtAfter(
                              formatRupiah(remainingDebtAfter),
                            ),
                            style: const TextStyle(
                              color: AppTheme.onPrimaryColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: FilledButton(
                key: const Key('pay_submit_button'),
                onPressed: canSubmit ? _submit : null,
                child: Text(l10n.paymentSubmitButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  const _InfoRow({
    required this.label,
    required this.value,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: Text(label, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: 8),
          Text(
            value,
            key: valueKey,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
