import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Snapshot displayed by [SyncStatusBadge] on every home screen.
class SyncIndicatorState {
  final int pendingCount;
  final int rejectedCount;
  final bool isServerDegraded;

  /// Some unsent record is older than one day (`UC-02`).
  final bool hasPendingOverOneDay;

  /// The phone clock differs from the server by more than 10 minutes (`UC-02`).
  final bool isClockSkewed;

  const SyncIndicatorState({
    this.pendingCount = 0,
    this.rejectedCount = 0,
    this.isServerDegraded = false,
    this.hasPendingOverOneDay = false,
    this.isClockSkewed = false,
  });

  SyncIndicatorState copyWith({
    int? pendingCount,
    int? rejectedCount,
    bool? isServerDegraded,
    bool? hasPendingOverOneDay,
    bool? isClockSkewed,
  }) => SyncIndicatorState(
    pendingCount: pendingCount ?? this.pendingCount,
    rejectedCount: rejectedCount ?? this.rejectedCount,
    isServerDegraded: isServerDegraded ?? this.isServerDegraded,
    hasPendingOverOneDay: hasPendingOverOneDay ?? this.hasPendingOverOneDay,
    isClockSkewed: isClockSkewed ?? this.isClockSkewed,
  );
}

/// Controller for the home-screen sync indicator.
class SyncIndicatorController extends Notifier<SyncIndicatorState> {
  final SyncIndicatorState initialState;

  SyncIndicatorController({this.initialState = const SyncIndicatorState()});

  @override
  SyncIndicatorState build() => initialState;

  void setPendingCount(int count) {
    state = state.copyWith(pendingCount: count < 0 ? 0 : count);
  }

  void setRejectedCount(int count) {
    state = state.copyWith(rejectedCount: count < 0 ? 0 : count);
  }

  void setServerDegraded(bool degraded) {
    state = state.copyWith(isServerDegraded: degraded);
  }

  void setPendingOverOneDay(bool value) {
    state = state.copyWith(hasPendingOverOneDay: value);
  }

  void setClockSkewed(bool value) {
    state = state.copyWith(isClockSkewed: value);
  }
}

final syncIndicatorProvider =
    NotifierProvider<SyncIndicatorController, SyncIndicatorState>(
      SyncIndicatorController.new,
    );

/// Compact status banner shown on home screens with unsynced count, server
/// outage notice, and shortcut to "Perlu tindakan" when rejections exist.
class SyncStatusBadge extends ConsumerWidget {
  const SyncStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(syncIndicatorProvider);

    final hasPending = state.pendingCount > 0;
    final bgColor = state.isServerDegraded || state.rejectedCount > 0
        ? AppTheme.errorBackgroundColor
        : hasPending
            ? AppTheme.warningBackgroundColor
            : AppTheme.lightGreenSurfaceColor;
    final fgColor = state.isServerDegraded || state.rejectedCount > 0
        ? AppTheme.errorColor
        : hasPending
            ? AppTheme.warningTextColor
            : AppTheme.primaryColor;

    final statusLabel = hasPending
        ? l10n.syncPendingCount(state.pendingCount)
        : l10n.syncAllSynced;

    return Container(
      key: const Key('sync_status_badge'),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                state.isServerDegraded
                    ? Icons.cloud_off_outlined
                    : hasPending
                        ? Icons.sync_outlined
                        : Icons.cloud_done_outlined,
                color: fgColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusLabel,
                  key: const Key('sync_status_label'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ),
            ],
          ),
          if (state.isServerDegraded) ...[
            const SizedBox(height: 6),
            Text(
              l10n.syncServerDegradedMessage,
              key: const Key('sync_server_degraded_text'),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppTheme.errorColor,
              ),
            ),
          ],
          if (state.hasPendingOverOneDay && !state.isServerDegraded) ...[
            const SizedBox(height: 6),
            Text(
              l10n.syncPendingOverOneDayMessage,
              key: const Key('sync_pending_over_one_day_text'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ],
          if (state.isClockSkewed) ...[
            const SizedBox(height: 6),
            Text(
              l10n.syncClockSkewedMessage,
              key: const Key('sync_clock_skewed_text'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ],
          if (state.rejectedCount > 0) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('open_action_required_button'),
                onPressed: () => context.push(actionRequiredRoute),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.errorColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                ),
                child: Text(
                  l10n.syncActionRequiredCount(state.rejectedCount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
