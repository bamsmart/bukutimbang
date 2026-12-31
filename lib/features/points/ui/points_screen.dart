import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/points/data/points_repository.dart';
import 'package:bukutimbang/features/points/domain/points_calculator.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PointsScreenArgs {
  final String tenancyId;
  final String monthYm;
  final bool isOwner;
  final TenancyPointsReport? preloadedReport;
  final List<LateExcuse> preloadedExcuses;

  const PointsScreenArgs({
    required this.tenancyId,
    required this.monthYm,
    required this.isOwner,
    this.preloadedReport,
    this.preloadedExcuses = const [],
  });
}

/// "Poin saya" (worker) and "Poin penggarap" (owner) screen (`UC-32-T4`, `UC-32-T6`).
///
/// Key rules enforced:
/// - Never displays words like "curang", "jujur", or "nakal".
/// - Owner view always displays the explicit disclaimer:
///   "Poin menilai kerajinan melapor. Poin tidak membuktikan semua hasil sudah dilaporkan."
/// - Every missed habit item is tappable to inspect the exact underlying record.
/// - Displays achievement percentage side-by-side when available (K6).
/// - Displays owner promise stats without any numeric score for the owner.
/// - Owner can configure bonus ceiling (effective next month if edited mid-month),
///   pay bonus (creates 100%-owner `biaya_kebun`), or decline with a reason.
class PointsScreen extends ConsumerStatefulWidget {
  final PointsScreenArgs args;

  const PointsScreen({super.key, required this.args});

  @override
  ConsumerState<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends ConsumerState<PointsScreen> {
  TenancyPointsReport? _report;
  List<LateExcuse> _excuses = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.args.preloadedReport != null) {
      _report = widget.args.preloadedReport;
      _excuses = widget.args.preloadedExcuses;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider);
    try {
      final rep = await ref.read(pointsRepositoryProvider).evaluateTenancyMonth(
            tenancyId: widget.args.tenancyId,
            monthYm: widget.args.monthYm,
            viewerOwnerAccountId: widget.args.isOwner ? session?.accountId : null,
          );
      final excuses = await ref
          .read(pointsRepositoryProvider)
          .listExcuses(widget.args.tenancyId);
      if (!mounted) return;
      setState(() {
        _report = rep;
        _excuses = excuses;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String _tierLabel(AppLocalizations l10n, DiligenceTier tier) {
    return switch (tier) {
      DiligenceTier.insufficientData => l10n.pointsInsufficientData,
      DiligenceTier.veryDiligent => l10n.pointsTierVeryDiligent,
      DiligenceTier.diligent => l10n.pointsTierDiligent,
      DiligenceTier.fair => l10n.pointsTierFair,
      DiligenceTier.needsHelp => l10n.pointsTierNeedsHelp,
    };
  }

  String _habitLabel(AppLocalizations l10n, ReportingHabit habit) {
    return switch (habit) {
      ReportingHabit.kabar => l10n.pointsHabitKabar,
      ReportingHabit.panen => l10n.pointsHabitPanen,
      ReportingHabit.jual => l10n.pointsHabitJual,
      ReportingHabit.setor => l10n.pointsHabitSetor,
      ReportingHabit.kerja => l10n.pointsHabitKerja,
      ReportingHabit.jawab => l10n.pointsHabitJawab,
    };
  }

  String _bonusStatusLabel(AppLocalizations l10n, MonthlyBonusStatus status) {
    return switch (status) {
      MonthlyBonusStatus.noBonus => l10n.pointsBonusMaxLabel(formatRupiah(0)),
      MonthlyBonusStatus.pending => l10n.pointsBonusStatusPending,
      MonthlyBonusStatus.held => l10n.pointsBonusStatusHeld,
      MonthlyBonusStatus.paid => l10n.pointsBonusStatusPaid,
      MonthlyBonusStatus.declined => l10n.pointsBonusStatusDeclined,
    };
  }

  Future<void> _writeExcuse(HabitObligationDetail detail) async {
    final l10n = AppLocalizations.of(context)!;
    final report = _report!;
    final reason = await askForText(
      context,
      title: l10n.pointsExcuseDialogTitle,
      label: l10n.pointsExcuseFieldLabel,
      missing: l10n.pointsExcuseMissing,
      button: l10n.pointsDialogSaveButton,
      fieldKey: const Key('points_excuse_field'),
    );
    if (reason == null || !mounted) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref
          .read(pointsRepositoryProvider)
          .submitExcuse(
            plotId: report.plotId,
            tenancyId: report.tenancyId,
            habit: detail.habit,
            tableName: detail.excuseTableName,
            rowId: detail.excuseKeyRowId,
            reason: reason,
            actorAccountId: session?.accountId ?? 'worker-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (widget.args.preloadedReport == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _respondExcuse(LateExcuse excuse, {required bool accept}) async {
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref
          .read(pointsRepositoryProvider)
          .respondToExcuse(
            excuseId: excuse.id,
            accept: accept,
            actorAccountId: session?.accountId ?? 'owner-local',
          );
      if (widget.args.preloadedReport == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The worker's own reason for [detail], or a button to write one.
  Widget _excuseFor(AppLocalizations l10n, HabitObligationDetail detail) {
    LateExcuse? latest;
    for (final e in _excuses) {
      if (e.matches(detail)) {
        latest = e;
        break;
      }
    }
    if (latest != null) {
      return Text(
        latest.isRejected
            ? l10n.pointsExcuseRejected(latest.reason)
            : l10n.pointsExcuseWaiting(latest.reason),
        key: Key('points_excuse_status_${detail.rowId}'),
      );
    }
    if (widget.args.isOwner || _report!.isClosed) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        key: Key('points_write_excuse_${detail.rowId}'),
        onPressed: _busy ? null : () => _writeExcuse(detail),
        child: Text(l10n.pointsExcuseWriteButton),
      ),
    );
  }

  Widget _waitingExcusesCard(
    AppLocalizations l10n,
    ThemeData theme,
    List<(HabitObligationDetail, LateExcuse)> waiting,
  ) => Card(
    key: const Key('points_excuse_card'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.pointsExcuseOwnerTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.pointsExcuseOwnerNote),
          for (final (detail, excuse) in waiting) ...[
            const Divider(height: 24),
            Text(
              '${_habitLabel(l10n, detail.habit)} • ${detail.summary}',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(excuse.reason),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    key: Key('points_excuse_accept_${excuse.id}'),
                    onPressed: _busy
                        ? null
                        : () => _respondExcuse(excuse, accept: true),
                    child: Text(l10n.pointsExcuseAcceptButton),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    key: Key('points_excuse_reject_${excuse.id}'),
                    onPressed: _busy
                        ? null
                        : () => _respondExcuse(excuse, accept: false),
                    child: Text(l10n.pointsExcuseRejectButton),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  Future<void> _showMissedDetail(HabitObligationDetail detail) async {
    final l10n = AppLocalizations.of(context)!;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('points_record_detail_dialog'),
        title: Text(l10n.pointsRecordDetailTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_habitLabel(l10n, detail.habit)),
            const SizedBox(height: 6),
            Text(detail.summary),
            const SizedBox(height: 6),
            Text('${detail.tableName} • ${detail.rowId}'),
            Text(detail.dateYmd),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.pointsDialogCloseButton),
          ),
        ],
      ),
    );
  }

  Future<void> _openBonusRuleDialog(TenancyPointsReport report) async {
    final l10n = AppLocalizations.of(context)!;
    final ctrl = TextEditingController(
      text: report.result.bonusMaxRupiah > 0
          ? report.result.bonusMaxRupiah.toString()
          : '',
    );
    final confirmed = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.pointsBonusRuleDialogTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('bonus_rule_amount_field'),
              controller: ctrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.pointsBonusRuleInputLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.pointsBonusRuleNextMonthNote,
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.exportCancelButton),
          ),
          FilledButton(
            key: const Key('bonus_rule_save_button'),
            onPressed: () {
              final raw = ctrl.text.replaceAll(RegExp(r'[^0-9]'), '');
              Navigator.of(ctx).pop(int.tryParse(raw) ?? 0);
            },
            child: Text(l10n.pointsDialogSaveButton),
          ),
        ],
      ),
    );
    if (confirmed == null || !mounted) return;

    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(pointsRepositoryProvider).saveBonusRule(
            plotId: report.plotId,
            tenancyId: report.tenancyId,
            bonusMaxRupiah: confirmed,
            currentMonthYm: report.monthYm,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (widget.args.preloadedReport == null) {
        await _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _payBonus(TenancyPointsReport report) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(pointsRepositoryProvider).payBonus(
            tenancyId: report.tenancyId,
            monthYm: report.monthYm,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.pointsBonusPaidSuccess)),
      );
      if (widget.args.preloadedReport == null) {
        await _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _declineBonus(TenancyPointsReport report) async {
    final l10n = AppLocalizations.of(context)!;
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.pointsBonusDeclineButton),
        content: TextField(
          key: const Key('bonus_decline_reason_field'),
          controller: ctrl,
          decoration: InputDecoration(
            labelText: l10n.pointsBonusDeclineReasonLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.exportCancelButton),
          ),
          FilledButton(
            key: const Key('bonus_decline_confirm_button'),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(l10n.pointsDialogSaveButton),
          ),
        ],
      ),
    );
    if (reason == null || reason.isEmpty || !mounted) return;

    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(pointsRepositoryProvider).declineBonus(
            tenancyId: report.tenancyId,
            monthYm: report.monthYm,
            reason: reason,
            actorAccountId: session?.accountId ?? 'owner-local',
          );
      if (widget.args.preloadedReport == null) {
        await _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final report = _report;

    return Scaffold(
      key: const Key('points_screen'),
      appBar: AppBar(
        title: Text(
          widget.args.isOwner ? l10n.pointsOwnerTitle : l10n.pointsWorkerTitle,
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : report == null || !report.shouldDisplayPoints
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppTheme.screenPadding),
                      child: Text(
                        l10n.pointsNotAvailable,
                        key: const Key('points_not_available'),
                        style: theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : _buildReportBody(context, l10n, theme, report),
      ),
    );
  }

  Widget _buildReportBody(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    TenancyPointsReport report,
  ) {
    final res = report.result;
    final missed = report.details
        .where((d) => !d.isOnTime)
        .toList(growable: false);
    final waiting = [
      if (widget.args.isOwner && !report.isClosed)
        for (final d in missed)
          for (final e in _excuses)
            if (e.isWaiting && e.matches(d)) (d, e),
    ];

    return ListView(
      padding: const EdgeInsets.all(AppTheme.screenPadding),
      children: [
        if (widget.args.isOwner) ...[
          Card(
            key: const Key('points_owner_disclaimer_card'),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                l10n.pointsOwnerDisclaimer,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          const SizedBox(height: AppTheme.cardGap),
        ],
        Card(
          key: const Key('points_score_card'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${report.plotName} • ${report.monthYm}',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      res.score != null
                          ? '${res.score}'
                          : l10n.pointsInsufficientData,
                      key: const Key('points_score_value'),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    if (res.score != null) ...[
                      const SizedBox(width: 12),
                      Text(
                        _tierLabel(l10n, res.tier),
                        key: const Key('points_tier_label'),
                        style: theme.textTheme.titleLarge,
                      ),
                    ],
                  ],
                ),
                if (report.achievementPercent != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.pointsAchievementSideBySide(report.achievementPercent!),
                    key: const Key('points_achievement_side_by_side'),
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (report.suggestRelaxation) ...[
          const SizedBox(height: AppTheme.cardGap),
          Card(
            key: const Key('points_relaxation_card'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(l10n.pointsRelaxationSuggestion),
            ),
          ),
        ],
        const SizedBox(height: AppTheme.cardGap),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final habit in ReportingHabit.values) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(_habitLabel(l10n, habit)),
                    trailing: Text(
                      report.habits.tallyFor(habit).required == 0
                          ? l10n.pointsHabitNoObligation
                          : l10n.pointsHabitTallyLabel(
                              report.habits.tallyFor(habit).onTime,
                              report.habits.tallyFor(habit).required,
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (waiting.isNotEmpty) ...[
          const SizedBox(height: AppTheme.cardGap),
          _waitingExcusesCard(l10n, theme, waiting),
        ],
        if (missed.isNotEmpty) ...[
          const SizedBox(height: AppTheme.cardGap),
          Card(
            key: const Key('points_missed_card'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.pointsMissedItemsTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final detail in missed) ...[
                    ListTile(
                      key: Key('points_missed_${detail.tableName}_${detail.rowId}'),
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.schedule_outlined),
                      title: Text(_habitLabel(l10n, detail.habit)),
                      subtitle: Text(detail.summary),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _showMissedDetail(detail),
                    ),
                    _excuseFor(l10n, detail),
                  ],
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: AppTheme.cardGap),
        Card(
          key: const Key('points_owner_promise_card'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.pointsOwnerPromiseTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.pointsOwnerPromiseRemits(
                    report.ownerPromise.remittancesConfirmedWithin3Days,
                    report.ownerPromise.totalRemittancesConfirmed,
                  ),
                ),
                Text(
                  l10n.pointsOwnerPromiseQuestions(
                    report.ownerPromise.questionsAnsweredWithin3Days,
                    report.ownerPromise.totalQuestionsAnswered,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.cardGap),
        Card(
          key: const Key('points_bonus_card'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.pointsBonusSectionTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.pointsBonusMaxLabel(formatRupiah(res.bonusMaxRupiah)),
                ),
                if (res.bonusMaxRupiah > 0) ...[
                  Text(
                    l10n.pointsBonusAmountLabel(formatRupiah(res.bonusRupiah)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _bonusStatusLabel(l10n, res.bonusStatus),
                    key: const Key('points_bonus_status_text'),
                    style: theme.textTheme.titleSmall,
                  ),
                  if (report.declineReason != null &&
                      report.declineReason!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(report.declineReason!),
                    ),
                ],
                if (widget.args.isOwner) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: AppTheme.primaryButtonMinHeight,
                    child: OutlinedButton(
                      key: const Key('points_set_bonus_rule_button'),
                      onPressed:
                          _busy ? null : () => _openBonusRuleDialog(report),
                      child: Text(l10n.pointsBonusSetRuleButton),
                    ),
                  ),
                  if (res.bonusStatus == MonthlyBonusStatus.pending) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: AppTheme.primaryButtonMinHeight,
                      child: FilledButton(
                        key: const Key('points_pay_bonus_button'),
                        onPressed: _busy ? null : () => _payBonus(report),
                        child: Text(l10n.pointsBonusPayButton),
                      ),
                    ),
                  ],
                  if (res.bonusStatus == MonthlyBonusStatus.pending ||
                      res.bonusStatus == MonthlyBonusStatus.held) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      key: const Key('points_decline_bonus_button'),
                      onPressed: _busy ? null : () => _declineBonus(report),
                      child: Text(l10n.pointsBonusDeclineButton),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
