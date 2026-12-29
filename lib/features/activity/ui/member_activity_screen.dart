import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/activity/data/member_activity_repository.dart';
import 'package:bukutimbang/features/activity/domain/member_activity_calculator.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Displays how regularly each member delivers across closed weighing sessions
/// (e.g. "12 dari 15 kali timbang", `UC-28-T3`).
class MemberActivityScreen extends ConsumerStatefulWidget {
  final String businessId;

  const MemberActivityScreen({super.key, required this.businessId});

  @override
  ConsumerState<MemberActivityScreen> createState() =>
      _MemberActivityScreenState();
}

class _MemberActivityScreenState extends ConsumerState<MemberActivityScreen> {
  List<MemberActivitySummary> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await ref
        .read(memberActivityRepositoryProvider)
        .loadActivity(businessId: widget.businessId);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  String _formatPercentFromBp(int bp) {
    final whole = bp ~/ 100;
    return '$whole%';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('member_activity_screen'),
      appBar: AppBar(title: Text(l10n.activityScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.screenPadding),
                  child: Text(
                    l10n.activityEmpty,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Text(
                    l10n.activityPeriodOneYearLabel,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final item in _items) ...[
                    Card(
                      key: Key('activity_member_${item.memberId}'),
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        title: Text(
                          item.nickname != null && item.nickname!.isNotEmpty
                              ? '${item.memberName} (${item.nickname})'
                              : item.memberName,
                          style: theme.textTheme.titleMedium,
                        ),
                        subtitle: Text(
                          l10n.activityRatioLabel(
                            item.attendedSessions,
                            item.eligibleClosedSessions,
                          ),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.lightGreenSurfaceColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _formatPercentFromBp(item.attendanceBp),
                            style: const TextStyle(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),
                  ],
                ],
              ),
      ),
    );
  }
}
