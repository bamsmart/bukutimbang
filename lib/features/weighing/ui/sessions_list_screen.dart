import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final sessionsListProvider =
    FutureProvider.family<List<SessionSummary>, String>((ref, businessId) {
      return ref
          .watch(weighingRepositoryProvider)
          .listSessionsWithTotals(businessId: businessId);
    });

/// Lists weighing sessions by location and date with totals (`UC-08-T7`).
class SessionsListScreen extends ConsumerWidget {
  final String businessId;

  const SessionsListScreen({
    super.key,
    required this.businessId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final sessionsAsync = ref.watch(sessionsListProvider(businessId));

    return Scaffold(
      key: const Key('sessions_list_screen'),
      appBar: AppBar(title: Text(l10n.weighingSessionsTitle)),
      body: SafeArea(
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(e.toString()),
          ),
          data: (sessions) {
            if (sessions.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.screenPadding),
                  child: Text(
                    l10n.weighingSessionsEmpty,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              itemCount: sessions.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppTheme.cardGap),
              itemBuilder: (context, index) {
                final item = sessions[index];
                final isOpen = item.session.status == WeighingSessionStatus.open;
                return Card(
                  key: Key('session_card_${item.session.id}'),
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${item.locationName} • ${item.session.dateYmd}',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isOpen
                                    ? AppTheme.lightGreenSurfaceColor
                                    : AppTheme.backgroundColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                isOpen
                                    ? l10n.weighingSessionOpenBadge
                                    : l10n.weighingSessionClosedBadge,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isOpen
                                      ? AppTheme.primaryColor
                                      : AppTheme.secondaryTextColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.weighingSessionSummary(
                            item.receiptCount,
                            formatKg(item.totalNettoGram),
                            formatRupiah(item.totalValueRupiah),
                          ),
                          style: theme.textTheme.bodyLarge,
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
