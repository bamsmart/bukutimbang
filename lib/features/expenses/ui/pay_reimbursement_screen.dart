import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PayReimbursementArgs {
  final String plotId;
  final String tenancyId;
  final int outstandingRupiah;
  final String actorAccountId;
  final String deviceCode;

  const PayReimbursementArgs({
    required this.plotId,
    required this.tenancyId,
    required this.outstandingRupiah,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Owner screen to pay back worker-advanced expenses (`bayar_penggantian`, `UC-22-T5`).
class PayReimbursementScreen extends ConsumerStatefulWidget {
  final PayReimbursementArgs args;

  const PayReimbursementScreen({super.key, required this.args});

  @override
  ConsumerState<PayReimbursementScreen> createState() =>
      _PayReimbursementScreenState();
}

class _PayReimbursementScreenState
    extends ConsumerState<PayReimbursementScreen> {
  late final TextEditingController _amountCtrl;
  LedgerSource _source = LedgerSource.transfer;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: widget.args.outstandingRupiah.toString(),
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = int.tryParse(
      _amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );
    if (amount == null || amount <= 0) return;

    setState(() => _saving = true);
    try {
      await ref.read(expenseRepositoryProvider).recordReimbursementPayment(
        plotId: widget.args.plotId,
        tenancyId: widget.args.tenancyId,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        amountRupiah: amount,
        source: _source,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.expensePayReimbursementSuccess)),
      );
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      key: const Key('pay_reimbursement_screen'),
      appBar: AppBar(title: Text(l10n.expensePayReimbursementTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(l10n.expenseReimbursementBalanceLabel),
              subtitle: Text(
                formatRupiah(widget.args.outstandingRupiah),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('pay_reimbursement_amount_field'),
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.expensePayReimbursementAmountLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<LedgerSource>(
            segments: [
              ButtonSegment(
                value: LedgerSource.transfer,
                label: Text(l10n.remitMethodTransfer),
              ),
              ButtonSegment(
                value: LedgerSource.cash,
                label: Text(l10n.remitMethodCash),
              ),
            ],
            selected: {_source},
            onSelectionChanged: (s) => setState(() => _source = s.first),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('pay_reimbursement_submit_button'),
              onPressed: _saving ? null : _submit,
              child: Text(l10n.expensePayReimbursementButton),
            ),
          ),
        ],
      ),
    );
  }
}
