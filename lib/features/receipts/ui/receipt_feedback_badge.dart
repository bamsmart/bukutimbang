import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Displays the member's receipt response status with both words and color
/// (`UC-09-T7`, `UC-09-T8`).
class ReceiptFeedbackBadge extends StatelessWidget {
  final ReceiptFeedbackStatus status;

  const ReceiptFeedbackBadge({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final (label, bg, fg, icon) = switch (status) {
      ReceiptFeedbackStatus.none => (
        l10n.receiptFeedbackNone,
        AppTheme.backgroundColor,
        AppTheme.secondaryTextColor,
        Icons.schedule_outlined,
      ),
      ReceiptFeedbackStatus.matched => (
        l10n.receiptFeedbackMatched,
        AppTheme.lightGreenSurfaceColor,
        AppTheme.primaryColor,
        Icons.check_circle_outline,
      ),
      ReceiptFeedbackStatus.disputed => (
        l10n.receiptFeedbackDisputed,
        AppTheme.errorBackgroundColor,
        AppTheme.errorColor,
        Icons.report_problem_outlined,
      ),
      ReceiptFeedbackStatus.disputedReplied => (
        l10n.receiptFeedbackDisputedReplied,
        AppTheme.warningBackgroundColor,
        AppTheme.warningTextColor,
        Icons.forum_outlined,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
