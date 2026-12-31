import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/points/data/points_repository.dart';
import 'package:bukutimbang/features/points/domain/points_calculator.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class WeeklyCheckinScreenArgs {
  final String? weekMondayYmd;
  final List<PendingWeeklyCheckinItem>? preloadedItems;

  const WeeklyCheckinScreenArgs({
    this.weekMondayYmd,
    this.preloadedItems,
  });
}

/// Monday weekly check-in screen (`UC-32-T3`):
/// - Lists only plots that had NO harvest and NO report last week.
/// - "Tidak panen" completes in 2 taps (tap "Tidak panen" -> tap reason),
///   working completely offline by writing directly to local SQLite.
class WeeklyCheckinScreen extends ConsumerStatefulWidget {
  final WeeklyCheckinScreenArgs args;

  const WeeklyCheckinScreen({
    super.key,
    this.args = const WeeklyCheckinScreenArgs(),
  });

  @override
  ConsumerState<WeeklyCheckinScreen> createState() =>
      _WeeklyCheckinScreenState();
}

class _WeeklyCheckinScreenState extends ConsumerState<WeeklyCheckinScreen> {
  List<PendingWeeklyCheckinItem> _items = const [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.args.preloadedItems != null) {
      _items = List<PendingWeeklyCheckinItem>.from(widget.args.preloadedItems!);
      _loading = false;
    } else {
      _load();
    }
  }

  String _resolvePreviousWeekMonday() {
    if (widget.args.weekMondayYmd != null) return widget.args.weekMondayYmd!;
    final now = ref.read(clockProvider).localToday();
    final lastWeek = now.subtract(const Duration(days: 7));
    return mondayOfWeekYmd(lastWeek);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final list = await ref
          .read(pointsRepositoryProvider)
          .listPendingWeeklyCheckins(
            workerAccountId: session.accountId,
            weekMondayYmd: _resolvePreviousWeekMonday(),
          );
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String _reasonLabel(AppLocalizations l10n, NoHarvestReason reason) {
    return switch (reason) {
      NoHarvestReason.rain => l10n.pointsReasonRain,
      NoHarvestReason.sick => l10n.pointsReasonSick,
      NoHarvestReason.holiday => l10n.pointsReasonHoliday,
      NoHarvestReason.leafFall => l10n.pointsReasonLeafFall,
      NoHarvestReason.notRipe => l10n.pointsReasonNotRipe,
      NoHarvestReason.other => l10n.pointsReasonOther,
    };
  }

  /// Tap 1: open reason picker sheet. Tap 2: save immediately to local SQLite.
  Future<void> _openReasonPicker(PendingWeeklyCheckinItem item) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showModalBottomSheet<NoHarvestReason>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.pointsWeeklyPickReasonTitle,
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              for (final reason in NoHarvestReason.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    height: AppTheme.primaryButtonMinHeight,
                    child: OutlinedButton(
                      key: Key('weekly_reason_${reason.dbValue}'),
                      onPressed: () => Navigator.of(ctx).pop(reason),
                      child: Text(_reasonLabel(l10n, reason)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;

    final session = ref.read(sessionControllerProvider);
    setState(() => _saving = true);
    try {
      await ref.read(pointsRepositoryProvider).submitNoHarvestReport(
            plotId: item.plotId,
            tenancyId: item.tenancyId,
            weekMondayYmd: item.weekMondayYmd,
            reason: picked,
            actorAccountId: session?.accountId ?? 'worker-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      setState(() {
        _items = _items
            .where((e) => e.tenancyId != item.tenancyId)
            .toList(growable: false);
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.pointsWeeklySavedMessage)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('weekly_checkin_screen'),
      appBar: AppBar(title: Text(l10n.pointsWeeklyCheckinTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppTheme.screenPadding),
                      child: Text(
                        l10n.pointsWeeklyCheckinEmpty,
                        key: const Key('weekly_checkin_empty'),
                        style: theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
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
                      return Card(
                        key: Key('weekly_checkin_item_${item.tenancyId}'),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                item.plotName,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.weekMondayYmd,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: AppTheme.primaryButtonMinHeight,
                                child: FilledButton(
                                  key: Key(
                                    'weekly_no_harvest_${item.tenancyId}',
                                  ),
                                  onPressed: _saving
                                      ? null
                                      : () => _openReasonPicker(item),
                                  child: Text(l10n.pointsWeeklyNoHarvestButton),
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
