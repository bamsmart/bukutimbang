import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/plots/data/plot_receipt_repository.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Worker screen to reject a `nota_lahan` ("Bukan panen dari kebun ini", `UC-16-T5`).
class RejectPlotReceiptScreen extends ConsumerStatefulWidget {
  final String plotReceiptId;

  const RejectPlotReceiptScreen({
    super.key,
    required this.plotReceiptId,
  });

  @override
  ConsumerState<RejectPlotReceiptScreen> createState() =>
      _RejectPlotReceiptScreenState();
}

class _RejectPlotReceiptScreenState
    extends ConsumerState<RejectPlotReceiptScreen> {
  final _reasonController = TextEditingController();
  bool _busy = false;
  String? _errorText;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider);
    final reason = _reasonController.text.trim();
    if (session == null || reason.isEmpty || _busy) return;

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      await ref.read(plotReceiptRepositoryProvider).rejectPlotReceipt(
        plotReceiptId: widget.plotReceiptId,
        reason: reason,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.plotRejectSuccess)),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = e.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('reject_plot_receipt_screen'),
      appBar: AppBar(title: Text(l10n.plotRejectReceiptTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.plotRejectReceiptHint,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('reject_plot_receipt_reason_field'),
                controller: _reasonController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: l10n.plotRejectReasonLabel,
                ),
                onChanged: (_) => setState(() {}),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: const TextStyle(color: AppTheme.errorColor),
                ),
              ],
              const Spacer(),
              FilledButton(
                key: const Key('reject_plot_receipt_submit_button'),
                onPressed: _busy || _reasonController.text.trim().isEmpty
                    ? null
                    : _submit,
                child: Text(l10n.plotRejectSubmitButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
