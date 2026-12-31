import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:bukutimbang/features/collector_reports/ui/collector_reports_screen.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_feedback_badge.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';
import 'package:bukutimbang/features/staff/domain/staff_security.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Loaded state for the Collector Home screen.
class CollectorHomeData {
  final Business? business;
  final CollectorDailySummary summary;
  final List<ReceiptFeedbackSummary> recentReceipts;
  final BusinessRole role;
  final StaffOfflineCheckResult? staffOfflineCheck;

  const CollectorHomeData({
    required this.business,
    required this.summary,
    this.recentReceipts = const [],
    this.role = BusinessRole.owner,
    this.staffOfflineCheck,
  });
}

final collectorHomeDataProvider = FutureProvider<CollectorHomeData>((ref) async {
  final session = ref.watch(sessionControllerProvider);
  if (session == null) {
    return const CollectorHomeData(
      business: null,
      summary: CollectorDailySummary(),
    );
  }

  final BusinessRepository businessRepo;
  final CollectorHomeRepository homeRepo;
  try {
    businessRepo = ref.watch(businessRepositoryProvider);
    homeRepo = ref.watch(collectorHomeRepositoryProvider);
  } catch (_) {
    return const CollectorHomeData(
      business: null,
      summary: CollectorDailySummary(),
    );
  }

  final business = await businessRepo.getPrimaryBusiness(session.accountId);
  if (business == null) {
    return const CollectorHomeData(
      business: null,
      summary: CollectorDailySummary(),
    );
  }

  final today = ref.watch(clockProvider).localToday();
  final ymd =
      '${today.year.toString().padLeft(4, '0')}-'
      '${today.month.toString().padLeft(2, '0')}-'
      '${today.day.toString().padLeft(2, '0')}';

  final summary = await homeRepo.loadDailySummary(
    businessId: business.id,
    dateIsoYmd: ymd,
  );

  var recentReceipts = const <ReceiptFeedbackSummary>[];
  try {
    final receiptRepo = ref.watch(receiptRepositoryProvider);
    recentReceipts = await receiptRepo.listRecentReceiptsWithFeedback(
      businessId: business.id,
      limit: 5,
    );
  } catch (_) {
    recentReceipts = const [];
  }

  var role = BusinessRole.owner;
  StaffOfflineCheckResult? staffOfflineCheck;
  try {
    final staffRepo = ref.watch(staffRepositoryProvider);
    role = await staffRepo.resolveRoleForBusiness(
      businessId: business.id,
      accountId: session.accountId,
    );
    if (role == BusinessRole.staff) {
      staffOfflineCheck = await staffRepo.checkOfflineWeighingAllowed(
        accountId: session.accountId,
        deviceCode: session.deviceCode,
      );
    }
  } catch (_) {
    role = BusinessRole.owner;
  }

  return CollectorHomeData(
    business: business,
    summary: summary,
    recentReceipts: recentReceipts,
    role: role,
    staffOfflineCheck: staffOfflineCheck,
  );
});

/// Collector home screen following `docs/desain/gambar/02-pengepul-BerandaPengepul.png`.
class CollectorHomeScreen extends ConsumerWidget {
  const CollectorHomeScreen({super.key});

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'BT';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final dataAsync = ref.watch(collectorHomeDataProvider);

    final data = dataAsync.value ??
        const CollectorHomeData(
          business: null,
          summary: CollectorDailySummary(),
        );
    final business = data.business;
    final summary = data.summary;

    return Scaffold(
      key: const Key('collector_home_screen'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Header row ──────────────────────────────────────────────
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.darkGreenColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      business != null ? _initials(business.name) : 'BT',
                      style: const TextStyle(
                        color: AppTheme.onPrimaryColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      business?.name ?? l10n.modeCollectorTitle,
                      key: const Key('collector_business_name'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    key: const Key('open_profile_button'),
                    tooltip: l10n.profileTitle,
                    icon: const Icon(Icons.person_outline),
                    onPressed: () => context.push(profileRoute),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SyncStatusBadge(),
              const SizedBox(height: AppTheme.cardGap),
              if (business == null)
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.collectorSetupHint,
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          key: const Key('collector_create_business_button'),
                          onPressed: () => context.push(createBusinessRoute),
                          child: Text(l10n.collectorHomeSetupButton),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                // ── Dark green hero weighing card ─────────────────────────
                Container(
                  decoration: BoxDecoration(
                    color: AppTheme.darkGreenColor,
                    borderRadius: BorderRadius.circular(
                      AppTheme.numberCardRadius,
                    ),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              l10n.collectorHomeTodayLabel,
                              style: const TextStyle(
                                color: AppTheme.onDarkGreenMutedColor,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          Text(
                            l10n.collectorHomeTodayReceipts(
                              summary.todayReceiptCount,
                            ),
                            style: const TextStyle(
                              color: AppTheme.onDarkGreenMutedColor,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatKg(summary.todayNettoGram),
                          key: const Key('collector_today_kg'),
                          style: AppTheme.weightNumberStyle.copyWith(
                            color: AppTheme.onPrimaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatRupiah(summary.todayValueRupiah),
                        key: const Key('collector_today_rupiah'),
                        style: const TextStyle(
                          color: AppTheme.onDarkGreenMutedColor,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        key: const Key('collector_weigh_now_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.highlightAccentColor,
                          foregroundColor: AppTheme.darkGreenColor,
                        ),
                        onPressed: () {
                          final check = data.staffOfflineCheck;
                          if (data.role == BusinessRole.staff &&
                              check != null &&
                              !check.allowed) {
                            showDialog<void>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                key: const Key('staff_offline_blocked_dialog'),
                                title: Text(l10n.staffOfflineLimitBlockedTitle),
                                content: Text(
                                  l10n.staffOfflineLimitBlockedBody,
                                ),
                                actions: [
                                  FilledButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    child: Text(l10n.actionCancel),
                                  ),
                                ],
                              ),
                            );
                            return;
                          }
                          context.push(
                            sessionsListRoute,
                            extra: business.id,
                          );
                        },
                        icon: const Icon(Icons.scale_outlined),
                        label: Text(l10n.collectorHomeWeighNowButton),
                      ),
                    ],
                  ),
                ),
                if (summary.pendingPriceCount > 0) ...[
                  const SizedBox(height: AppTheme.cardGap),
                  InkWell(
                    key: const Key('collector_pending_price_card'),
                    onTap: () => context.push(
                      pricePendingListRoute,
                      extra: business.id,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.warningBackgroundColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.schedule_outlined,
                            color: AppTheme.warningTextColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.pricePendingSummaryCallout(
                                summary.pendingPriceCount,
                                formatKg(summary.pendingPriceNettoGram),
                              ),
                              style: const TextStyle(
                                color: AppTheme.warningTextColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppTheme.cardGap),
                // ── Unpaid summary card ───────────────────────────────────
                Card(
                  margin: EdgeInsets.zero,
                  child: InkWell(
                    key: const Key('collector_unpaid_card'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.push(
                      collectorReportsRoute,
                      extra: CollectorReportsArgs(
                        businessId: business.id,
                        initialTabIndex: 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.collectorHomeUnpaidTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          if (summary.unpaidReceiptCount == 0)
                            Text(
                              l10n.collectorHomeUnpaidNone,
                              key: const Key('collector_unpaid_summary'),
                              style: theme.textTheme.bodyMedium,
                            )
                          else
                            Text(
                              '${l10n.collectorHomeUnpaidSummary(summary.unpaidReceiptCount)} • ${formatRupiah(summary.unpaidTotalRupiah)}',
                              key: const Key('collector_unpaid_summary'),
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (data.recentReceipts.isNotEmpty) ...[
                  const SizedBox(height: AppTheme.cardGap),
                  Card(
                    key: const Key('collector_recent_receipts_card'),
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.collectorHomeRecentReceiptsTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          for (final item in data.recentReceipts) ...[
                            InkWell(
                              key: Key('home_receipt_${item.receiptId}'),
                              onTap: () => context.push(
                                receiptReviewRoute,
                                extra: item.receiptId,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${item.memberName} • ${item.number}',
                                            style: theme.textTheme.bodyLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          Text(
                                            '${formatKg(item.totalNettoGram)} • ${item.totalValueRupiah != null ? formatRupiah(item.totalValueRupiah!) : l10n.receiptPricePendingText}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    ReceiptFeedbackBadge(
                                      key: Key(
                                        'home_receipt_badge_${item.receiptId}',
                                      ),
                                      status: item.feedbackStatus,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: business == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _NavItem(
                        icon: Icons.home_outlined,
                        label: l10n.navHome,
                        selected: true,
                        onTap: () {},
                      ),
                      _NavItem(
                        buttonKey: const Key('nav_members'),
                        icon: Icons.people_outline,
                        label: l10n.navMembers,
                        selected: false,
                        onTap: () => context.push(
                          membersListRoute,
                          extra: business.id,
                        ),
                      ),
                      if (StaffMenuPermissions.forRole(
                        data.role,
                      ).canViewProfitAndSales)
                        _NavItem(
                          buttonKey: const Key('nav_reports'),
                          icon: Icons.bar_chart_outlined,
                          label: l10n.navReports,
                          selected: false,
                          onTap: () => context.push(
                            collectorReportsRoute,
                            extra: CollectorReportsArgs(
                              businessId: business.id,
                            ),
                          ),
                        ),
                      if (StaffMenuPermissions.forRole(
                        data.role,
                      ).canManageBusinessSettings)
                        _NavItem(
                          buttonKey: const Key('nav_business_settings'),
                          icon: Icons.tune_outlined,
                          label: l10n.navSettings,
                          selected: false,
                          onTap: () => context.push(
                            businessSettingsRoute,
                            extra: business.id,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final Key? buttonKey;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppTheme.primaryColor : AppTheme.secondaryTextColor;
    // Equal widths and a shrinking label keep four items on one row with a
    // large system font.
    return Expanded(
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: selected
              ? BoxDecoration(
                  color: AppTheme.lightGreenSurfaceColor,
                  borderRadius: BorderRadius.circular(16),
                )
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
