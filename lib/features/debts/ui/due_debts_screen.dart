import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/debts/data/debt_due_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_fifo_allocator.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Displays debts due within 7 days or already overdue, with a manual WA
/// reminder button (`UC-28-T3`).
///
/// Rules:
/// - Disputed debts (`keadaan_utang == 'dipersoalkan'`) NEVER show "Ingatkan".
/// - No automatic paid messages: WhatsApp opens ONLY when the collector taps
///   "Ingatkan".
class DueDebtsScreen extends ConsumerStatefulWidget {
  final String businessId;

  const DueDebtsScreen({super.key, required this.businessId});

  @override
  ConsumerState<DueDebtsScreen> createState() => _DueDebtsScreenState();
}

class _DueDebtsScreenState extends ConsumerState<DueDebtsScreen> {
  List<DueDebtReminderItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await ref
        .read(debtDueRepositoryProvider)
        .listDueDebts(businessId: widget.businessId);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _remindViaWhatsapp(DueDebtReminderItem item) async {
    final l10n = AppLocalizations.of(context)!;
    final message = l10n.dueDebtsWaMessage(
      item.memberName,
      formatRupiah(item.remainingAmount),
      item.dueDateYmd,
    );
    await ref.read(whatsappLauncherProvider).openInvite(
          whatsappNumber: item.whatsappNumber,
          message: message,
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('due_debts_screen'),
      appBar: AppBar(title: Text(l10n.dueDebtsScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.screenPadding),
                  child: Text(
                    l10n.dueDebtsEmpty,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                itemCount: _items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppTheme.cardGap),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  final (badgeBg, badgeFg, badgeLabel) = item.isOverdue
                      ? (
                          AppTheme.errorBackgroundColor,
                          AppTheme.errorColor,
                          l10n.dueDebtsOverdueBadge(-item.daysUntilDue),
                        )
                      : item.daysUntilDue == 0
                      ? (
                          AppTheme.warningBackgroundColor,
                          AppTheme.warningTextColor,
                          l10n.dueDebtsTodayBadge,
                        )
                      : (
                          AppTheme.warningBackgroundColor,
                          AppTheme.warningTextColor,
                          l10n.dueDebtsSoonBadge(item.daysUntilDue),
                        );

                  return Card(
                    key: Key('due_debt_card_${item.ledgerId}'),
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  item.memberName,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  badgeLabel,
                                  style: TextStyle(
                                    color: badgeFg,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${formatRupiah(item.remainingAmount)} • ${item.dueDateYmd}',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (!item.canRemind)
                            Text(
                              l10n.dueDebtsDisputedNote,
                              key: Key('due_debt_disputed_${item.ledgerId}'),
                              style: const TextStyle(
                                color: AppTheme.warningTextColor,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                key: Key('due_debt_remind_${item.ledgerId}'),
                                icon: const Icon(Icons.chat_outlined),
                                label: Text(l10n.dueDebtsRemindButton),
                                onPressed: () => _remindViaWhatsapp(item),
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
