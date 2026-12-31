import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/correction.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Screen for resolving suspected double offline payments (`UC-11-T4`) and
/// payments that reached a receipt already cancelled elsewhere (`UC-13-T6`).
class DuplicatePaymentsScreen extends ConsumerStatefulWidget {
  final String businessId;

  const DuplicatePaymentsScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<DuplicatePaymentsScreen> createState() =>
      _DuplicatePaymentsScreenState();
}

class _DuplicatePaymentsScreenState
    extends ConsumerState<DuplicatePaymentsScreen> {
  List<DuplicatePaymentAlert> _alerts = const [];
  List<OrphanedPaymentOnCancelledReceipt> _orphans = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final alerts = await ref
        .read(paymentRepositoryProvider)
        .listDuplicatePaymentAlerts(widget.businessId);
    final orphans = await ref
        .read(receiptRepositoryProvider)
        .listOrphanedPaymentsOnCancelledReceipts(widget.businessId);
    if (!mounted) return;
    setState(() {
      _alerts = alerts;
      _orphans = orphans;
      _loading = false;
    });
  }

  Future<void> _resolve(
    DuplicatePaymentAlert alert,
    DuplicatePaymentResolution resolution,
  ) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _busy || alert.paymentGroups.isEmpty) return;

    setState(() => _busy = true);
    try {
      // Target the latest payment group in the duplicate pair.
      final targetGroup = alert.paymentGroups.last;
      await ref.read(paymentRepositoryProvider).resolveDuplicatePayment(
        businessId: widget.businessId,
        receiptId: alert.receiptId,
        targetPaymentGroupId: targetGroup.groupId,
        resolution: resolution,
        reason: '',
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.paymentDuplicateResolvedSuccess)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _moveToDeposit(OrphanedPaymentOnCancelledReceipt orphan) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _busy) return;
    final l10n = AppLocalizations.of(context)!;

    setState(() => _busy = true);
    try {
      await ref
          .read(receiptRepositoryProvider)
          .convertOrphanedPaymentToDeposit(
            receiptId: orphan.receiptId,
            reason: l10n.orphanPaymentReason,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.paymentDuplicateResolvedSuccess)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _buildOrphan(OrphanedPaymentOnCancelledReceipt orphan) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      key: Key('orphan_payment_${orphan.receiptId}'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${orphan.memberName} • ${orphan.receiptNumber}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              l10n.orphanPaymentBanner(
                formatRupiah(orphan.paidAmountRupiah),
                orphan.paymentDeviceCode,
              ),
              style: const TextStyle(
                color: AppTheme.warningTextColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: Key('orphan_to_deposit_${orphan.receiptId}'),
              onPressed: _busy ? null : () => _moveToDeposit(orphan),
              child: Text(l10n.orphanPaymentToDepositButton),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('duplicate_payments_screen'),
      appBar: AppBar(title: Text(l10n.paymentDuplicateScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _alerts.isEmpty && _orphans.isEmpty
                ? Center(child: Text(l10n.paymentDuplicateEmpty))
                : ListView.separated(
                    padding: const EdgeInsets.all(AppTheme.screenPadding),
                    itemCount: _alerts.length + _orphans.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppTheme.cardGap),
                    itemBuilder: (context, index) {
                      if (index >= _alerts.length) {
                        return _buildOrphan(_orphans[index - _alerts.length]);
                      }
                      final alert = _alerts[index];
                      return Card(
                        key: Key('duplicate_alert_${alert.receiptId}'),
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${alert.memberName} • ${alert.receiptNumber}',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                l10n.paymentDuplicateBanner(
                                  alert.deviceCodes.join(', '),
                                  formatRupiah(alert.overpaidRupiah),
                                ),
                                style: const TextStyle(
                                  color: AppTheme.warningTextColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                key: Key('dup_both_paid_${alert.receiptId}'),
                                onPressed: _busy
                                    ? null
                                    : () => _resolve(
                                          alert,
                                          DuplicatePaymentResolution
                                              .bothPaidToDeposit,
                                        ),
                                child: Text(
                                  l10n.paymentDuplicateChoiceBothPaid,
                                ),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                key: Key(
                                  'dup_recorded_twice_${alert.receiptId}',
                                ),
                                onPressed: _busy
                                    ? null
                                    : () => _resolve(
                                          alert,
                                          DuplicatePaymentResolution
                                              .recordedTwiceReverse,
                                        ),
                                child: Text(
                                  l10n.paymentDuplicateChoiceRecordedTwice,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
