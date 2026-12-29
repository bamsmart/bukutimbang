import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Displays the full side-by-side / chronological correction chain of receipts
/// (`UC-13-T3`, K2), supporting 2+ consecutive corrections.
class ReceiptChainSection extends StatelessWidget {
  final List<Receipt> chain;
  final String currentReceiptId;
  final ValueChanged<String>? onSelectReceipt;

  const ReceiptChainSection({
    super.key,
    required this.chain,
    required this.currentReceiptId,
    this.onSelectReceipt,
  });

  @override
  Widget build(BuildContext context) {
    if (chain.length <= 1) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Card(
      key: const Key('receipt_chain_section'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.correctionChainTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < chain.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _ChainItemTile(
                receipt: chain[i],
                index: i,
                totalCount: chain.length,
                isCurrent: chain[i].id == currentReceiptId,
                onTap: onSelectReceipt == null
                    ? null
                    : () => onSelectReceipt!(chain[i].id),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChainItemTile extends StatelessWidget {
  final Receipt receipt;
  final int index;
  final int totalCount;
  final bool isCurrent;
  final VoidCallback? onTap;

  const _ChainItemTile({
    required this.receipt,
    required this.index,
    required this.totalCount,
    required this.isCurrent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isCancelled = receipt.status == ReceiptStatus.cancelled;

    final badgeBg = isCancelled
        ? AppTheme.errorBackgroundColor
        : AppTheme.lightGreenSurfaceColor;
    final badgeFg = isCancelled ? AppTheme.errorColor : AppTheme.primaryColor;
    final badgeLabel = isCancelled
        ? l10n.correctionStatusCancelled
        : l10n.correctionStatusActive;
    final roleLabel = index == totalCount - 1
        ? l10n.correctionNewLabel
        : l10n.correctionOldLabel;

    return InkWell(
      key: Key('chain_receipt_${receipt.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isCurrent ? AppTheme.lightGreenSurfaceColor : AppTheme.backgroundColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent ? AppTheme.primaryColor : AppTheme.borderColor,
            width: isCurrent ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$roleLabel #${index + 1} • ${receipt.number}',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatKg(receipt.totalNettoGram)} • ${receipt.totalValueRupiah != null ? formatRupiah(receipt.totalValueRupiah!) : l10n.receiptPricePendingText}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (receipt.correctionReason != null &&
                      receipt.correctionReason!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      receipt.correctionReason!,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                badgeLabel,
                style: TextStyle(
                  color: badgeFg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
