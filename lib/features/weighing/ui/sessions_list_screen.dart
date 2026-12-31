import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_session_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final sessionsListProvider =
    FutureProvider.family<List<SessionSummary>, String>((ref, businessId) {
      return ref
          .watch(weighingRepositoryProvider)
          .listSessionsWithTotals(businessId: businessId);
    });

/// Lists weighing sessions by location and date with totals (`UC-08-T7`) and
/// starts or continues one.
class SessionsListScreen extends ConsumerStatefulWidget {
  final String businessId;

  const SessionsListScreen({super.key, required this.businessId});

  @override
  ConsumerState<SessionsListScreen> createState() => _SessionsListScreenState();
}

class _SessionsListScreenState extends ConsumerState<SessionsListScreen> {
  bool _busy = false;

  Future<void> _openSession(
    WeighingSession session,
    String locationName,
  ) async {
    await context.push(
      weighingSessionRoute,
      extra: WeighingSessionArgs(session: session, locationName: locationName),
    );
    ref.invalidate(sessionsListProvider(widget.businessId));
    ref.invalidate(collectorHomeDataProvider);
  }

  Future<WeighingLocation?> _pickLocation() async {
    final l10n = AppLocalizations.of(context)!;
    final locations =
        (await ref
                .read(businessRepositoryProvider)
                .listLocations(widget.businessId))
            .where((l) => l.isActive)
            .toList(growable: false);
    if (!mounted) return null;
    if (locations.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.weighingNoLocation)));
      return null;
    }
    if (locations.length == 1) return locations.single;
    return showDialog<WeighingLocation>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.weighingPickLocationTitle),
        children: [
          for (final l in locations)
            ListTile(
              key: Key('pick_location_${l.id}'),
              minTileHeight: 56,
              title: Text(l.name),
              onTap: () => Navigator.of(ctx).pop(l),
            ),
        ],
      ),
    );
  }

  Future<void> _start() async {
    final account = ref.read(sessionControllerProvider);
    if (account == null || _busy) return;
    final l10n = AppLocalizations.of(context)!;
    final repo = ref.read(weighingRepositoryProvider);
    setState(() => _busy = true);
    try {
      final location = await _pickLocation();
      if (location == null || !mounted) return;
      final todayYmd = ref
          .read(clockProvider)
          .localToday()
          .toIso8601String()
          .substring(0, 10);

      final previous = await repo.findOpenPreviousSession(
        businessId: widget.businessId,
        locationId: location.id,
        todayYmd: todayYmd,
      );
      if (!mounted) return;
      if (previous != null) {
        final keepOld = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(l10n.weighingPreviousSessionTitle(previous.dateYmd)),
            content: Text(l10n.weighingPreviousSessionBody),
            actions: [
              TextButton(
                key: const Key('previous_session_new'),
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l10n.weighingNewSessionButton),
              ),
              FilledButton(
                key: const Key('previous_session_continue'),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(l10n.weighingResumeDraftButton),
              ),
            ],
          ),
        );
        if (keepOld == null || !mounted) return;
        if (keepOld) return await _openSession(previous, location.name);
      }

      final session = await repo.openOrContinueSession(
        businessId: widget.businessId,
        locationId: location.id,
        dateYmd: todayYmd,
        actorAccountId: account.accountId,
        deviceCode: account.deviceCode,
      );
      if (mounted) await _openSession(session, location.name);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final sessionsAsync = ref.watch(sessionsListProvider(widget.businessId));

    return Scaffold(
      key: const Key('sessions_list_screen'),
      appBar: AppBar(title: Text(l10n.weighingSessionsTitle)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: FilledButton.icon(
            key: const Key('start_weighing_button'),
            onPressed: _busy ? null : _start,
            icon: const Icon(Icons.scale_outlined),
            label: Text(l10n.weighingStartButton),
          ),
        ),
      ),
      body: SafeArea(
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(l10n.friendlyErrorMessage),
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
                final isOpen =
                    item.session.status == WeighingSessionStatus.open;
                return Card(
                  key: Key('session_card_${item.session.id}'),
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: isOpen
                        ? () => _openSession(item.session, item.locationName)
                        : null,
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
                          if (item.draftCount > 0)
                            Text(
                              l10n.weighingDraftCount(item.draftCount),
                              style: const TextStyle(
                                color: AppTheme.warningTextColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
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
