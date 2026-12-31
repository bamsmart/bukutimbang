import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Worker agreement screen (`UC-15-T3`).
///
/// Explicitly discloses share rules, `batas_hari_setor`, `batas_hari_kosong`,
/// automatic checks, photo location capture, and possible random field checks
/// BEFORE the worker taps Setuju or Tolak.
class WorkerAgreementScreen extends ConsumerStatefulWidget {
  final String tenancyId;

  const WorkerAgreementScreen({
    super.key,
    required this.tenancyId,
  });

  @override
  ConsumerState<WorkerAgreementScreen> createState() =>
      _WorkerAgreementScreenState();
}

class _WorkerAgreementScreenState extends ConsumerState<WorkerAgreementScreen> {
  WorkerTenancyOverview? _overview;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final overview = await ref
        .read(plotRepositoryProvider)
        .getTenancyOverview(widget.tenancyId);
    if (!mounted) return;
    setState(() {
      _overview = overview;
      _loading = false;
    });
  }

  Future<void> _accept() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _busy) return;
    setState(() => _busy = true);
    try {
      final code = await ref.read(plotRepositoryProvider).acceptWorkerTenancy(
        tenancyId: widget.tenancyId,
        workerAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.plotsAgreementAcceptedSuccess)),
      );
      Navigator.of(context).pop(code);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(plotRepositoryProvider).rejectWorkerTenancy(
        tenancyId: widget.tenancyId,
        workerAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.plotsAgreementRejectedMessage)),
      );
      Navigator.of(context).pop(null);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Answers a new share proposed on a tenancy that is already active (`K3`).
  Future<void> _answerShareChange({required bool accept}) async {
    final session = ref.read(sessionControllerProvider);
    final rule = _overview?.pendingRule;
    if (session == null || rule == null || _busy) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(plotRepositoryProvider);
      if (accept) {
        await repo.approveShareRuleChange(
          shareRuleId: rule.id,
          approvedByOwner: false,
        );
      } else {
        await repo.declineShareRuleChange(
          tenancyId: widget.tenancyId,
          workerAccountId: session.accountId,
          deviceCode: session.deviceCode,
        );
      }
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? l10n.plotsShareChangeAccepted
                : l10n.plotsShareChangeDeclined,
          ),
        ),
      );
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final overview = _overview;
    final rule = overview?.pendingRule ?? overview?.activeRule;
    if (overview != null && overview.hasShareRuleToAnswer) {
      return _ShareChangeView(
        overview: overview,
        busy: _busy,
        onAnswer: (accept) => _answerShareChange(accept: accept),
      );
    }

    return Scaffold(
      key: const Key('worker_agreement_screen'),
      appBar: AppBar(title: Text(l10n.plotsAgreementTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : overview == null
                ? Center(child: Text(l10n.plotsEmptyWorkerHint))
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppTheme.screenPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Card(
                                margin: EdgeInsets.zero,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        overview.plot.name,
                                        style: theme.textTheme.titleLarge,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${overview.plot.commodity == PlotCommodity.rubber ? l10n.commodityRubber : l10n.commodityOilPalm} • ${formatM2AsHectares(overview.plot.areaM2)}',
                                        style: theme.textTheme.bodyLarge,
                                      ),
                                      if (rule != null) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          overview.tenancy.wageMode ==
                                                  WageMode.wage
                                              ? l10n.plotsWageBadge
                                              : '${l10n.plotsStep3Question} ${formatShareBp(rule.ownerShareBp)}',
                                          style: theme.textTheme.bodyLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.primaryColor,
                                              ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppTheme.cardGap),
                              Card(
                                key: const Key('worker_monitoring_disclosure'),
                                margin: EdgeInsets.zero,
                                color: AppTheme.warningBackgroundColor,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.plotsAgreementMonitoringTitle,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              color: AppTheme.warningTextColor,
                                            ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        l10n.plotsAgreementMonitoringBody(
                                          overview.plot.maxRemitDays,
                                          overview.plot.maxIdleDays,
                                        ),
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: AppTheme.warningTextColor,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(AppTheme.screenPadding),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilledButton(
                              key: const Key('worker_accept_button'),
                              onPressed: _busy ? null : _accept,
                              child: Text(l10n.plotsAgreementAcceptButton),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              key: const Key('worker_reject_button'),
                              onPressed: _busy ? null : _reject,
                              child: Text(l10n.plotsAgreementRejectButton),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _ShareChangeView extends StatelessWidget {
  final WorkerTenancyOverview overview;
  final bool busy;
  final ValueChanged<bool> onAnswer;

  const _ShareChangeView({
    required this.overview,
    required this.busy,
    required this.onAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final active = overview.activeRule;
    final proposed = overview.pendingRule!;
    String worker(int ownerBp) => formatShareBp(10000 - ownerBp);

    return Scaffold(
      key: const Key('worker_share_change_screen'),
      appBar: AppBar(title: Text(l10n.plotsShareChangeTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          children: [
            Text(overview.plot.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              l10n.plotsShareChangeQuestion,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: AppTheme.cardGap),
            if (active != null)
              Text(
                l10n.plotsShareChangeNow(
                  worker(active.ownerShareBp),
                  formatShareBp(active.ownerShareBp),
                ),
                style: theme.textTheme.bodyLarge,
              ),
            const SizedBox(height: 8),
            Text(
              l10n.plotsShareChangeNew(
                worker(proposed.ownerShareBp),
                formatShareBp(proposed.ownerShareBp),
              ),
              style: theme.textTheme.titleLarge?.copyWith(
                color: AppTheme.primaryColor,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(AppTheme.screenPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('share_change_accept'),
              onPressed: busy ? null : () => onAnswer(true),
              child: Text(l10n.plotsShareChangeAccept),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('share_change_decline'),
              onPressed: busy ? null : () => onAnswer(false),
              child: Text(l10n.plotsShareChangeDecline),
            ),
          ],
        ),
      ),
    );
  }
}
