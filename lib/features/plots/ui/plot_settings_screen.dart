import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens WhatsApp with the worker invitation link (`UC-15`, step 6).
Future<void> shareWorkerInvite(
  WidgetRef ref,
  AppLocalizations l10n, {
  required String workerName,
  required String plotName,
  required String inviteUrl,
}) => ref
    .read(whatsappLauncherProvider)
    .openInvite(
      message: l10n.plotSettingsInviteWaMessage(
        workerName,
        plotName,
        inviteUrl,
      ),
    );

/// Owner screen for plot facts that change after registration (`UC-15-T7`):
/// area, workers, share rules, and account links.
///
/// Keys for widget tests: `plot_settings_area_button`,
/// `plot_settings_add_worker_button`, and per tenancy
/// `plot_settings_share_<id>`, `plot_settings_approve_<id>`,
/// `plot_settings_invite_<id>`.
class PlotSettingsScreen extends ConsumerStatefulWidget {
  final String plotId;

  const PlotSettingsScreen({super.key, required this.plotId});

  @override
  ConsumerState<PlotSettingsScreen> createState() => _PlotSettingsScreenState();
}

class _PlotSettingsScreenState extends ConsumerState<PlotSettingsScreen> {
  PlotDetail? _detail;
  bool _loading = true;
  bool _busy = false;

  PlotRepository get _repo => ref.read(plotRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider);
    final plots = session == null
        ? const <PlotDetail>[]
        : await _repo.listOwnerPlots(session.accountId);
    if (!mounted) return;
    setState(() {
      _detail = plots.where((p) => p.plot.id == widget.plotId).firstOrNull;
      _loading = false;
    });
  }

  /// Runs one change, reloads the screen, and shows [done].
  Future<void> _run(Future<String?> Function() change) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final message = await change();
      await _load();
      if (!mounted || message == null) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeArea(Plot plot) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;
    final change = await showModalBottomSheet<({int areaM2, String reason})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AreaSheet(currentAreaM2: plot.areaM2),
    );
    if (change == null) return;
    await _run(() async {
      await _repo.updatePlotArea(
        plotId: plot.id,
        newAreaM2: change.areaM2,
        effectiveYearMonth: _today().substring(0, 7),
        reason: change.reason,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      return l10n.plotSettingsAreaSaved;
    });
  }

  Future<void> _changeShare(TenancyDetail detail) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    final tenancy = detail.tenancy;
    if (session == null) return;
    final onPaper = tenancy.workerAccountId == null;
    final shareBp = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ShareSheet(
        workerName: tenancy.workerName,
        currentBp: detail.activeRule?.ownerShareBp,
        signedOnPaper: onPaper,
      ),
    );
    if (shareBp == null) return;
    await _run(() async {
      final ruleId = ref.read(idGeneratorProvider).nextId();
      // A worker without an account agrees by signing on paper, so the photo
      // of that paper is what makes the new share valid.
      final photo = onPaper ? await _photographAgreement(ruleId) : null;
      if (onPaper && photo == null) return l10n.plotSettingsPaperPhotoRequired;
      await _repo.proposeShareRuleChange(
        plotId: tenancy.plotId,
        tenancyId: tenancy.id,
        newOwnerShareBp: shareBp,
        effectiveFromYmd: _today(),
        proposedByOwner: true,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
        paperAgreementMethod: onPaper ? AgreementMethod.paper : null,
        agreementPhotoPath: photo,
        shareRuleId: ruleId,
      );
      return onPaper
          ? l10n.plotSettingsShareSaved
          : l10n.plotSettingsShareProposed(tenancy.workerName);
    });
  }

  Future<String?> _photographAgreement(String ruleId) async {
    try {
      return await ref
          .read(photoCaptureServiceProvider)
          .captureAndQueue(table: 'aturan_bagi', rowId: ruleId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _approveShare(ShareRule rule) async {
    final l10n = AppLocalizations.of(context)!;
    await _run(() async {
      await _repo.approveShareRuleChange(
        shareRuleId: rule.id,
        approvedByOwner: true,
      );
      return l10n.plotSettingsShareSaved;
    });
  }

  Future<void> _invite(Plot plot, Tenancy tenancy) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;
    if (tenancy.workerAccountId != null) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.plotSettingsDetachTitle(tenancy.workerName)),
          content: Text(l10n.plotSettingsDetachBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              key: const Key('plot_settings_detach_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.plotSettingsDetachConfirm),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }
    await _run(() async {
      final invite = await _repo.detachWorkerAccountAndReinvite(
        tenancyId: tenancy.id,
        reason: l10n.plotSettingsReinviteReason,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      await shareWorkerInvite(
        ref,
        l10n,
        workerName: tenancy.workerName,
        plotName: plot.name,
        inviteUrl: invite.inviteUrl,
      );
      return l10n.memberDetailInviteCreated;
    });
  }

  Future<void> _addWorker(Plot plot) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;
    final worker = await showModalBottomSheet<_NewWorker>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _NewWorkerSheet(),
    );
    if (worker == null) return;
    await _run(() async {
      final added = await _repo.addTenancyToPlot(
        plotId: plot.id,
        ownerAccountId: session.accountId,
        deviceCode: session.deviceCode,
        workerSetupMode: worker.mode,
        workerName: worker.name,
        wageMode: worker.wageMode,
        ownerShareBp: worker.ownerShareBp,
      );
      final inviteUrl = added.inviteUrl;
      if (inviteUrl == null) return l10n.plotSettingsWorkerAdded(worker.name);
      await shareWorkerInvite(
        ref,
        l10n,
        workerName: worker.name,
        plotName: plot.name,
        inviteUrl: inviteUrl,
      );
      return l10n.memberDetailInviteCreated;
    });
  }

  String _today() => ref
      .read(clockProvider)
      .localToday()
      .toIso8601String()
      .substring(0, 10);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final detail = _detail;

    return Scaffold(
      key: const Key('plot_settings_screen'),
      appBar: AppBar(title: Text(l10n.plotSettingsTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : detail == null
            ? Center(child: Text(l10n.plotsEmptyOwnerHint))
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Text(detail.plot.name, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: AppTheme.cardGap),
                  _SettingsCard(
                    title: l10n.plotSettingsAreaTitle,
                    lines: [formatM2AsHectares(detail.plot.areaM2)],
                    actions: [
                      OutlinedButton(
                        key: const Key('plot_settings_area_button'),
                        onPressed: _busy
                            ? null
                            : () => _changeArea(detail.plot),
                        child: Text(l10n.plotsUpdateAreaButton),
                      ),
                    ],
                  ),
                  for (final t in detail.tenancies)
                    if (t.tenancy.status == TenancyStatus.waiting ||
                        t.tenancy.status == TenancyStatus.active)
                      _tenancyCard(l10n, detail.plot, t),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 58,
                    child: FilledButton.icon(
                      key: const Key('plot_settings_add_worker_button'),
                      onPressed: _busy ? null : () => _addWorker(detail.plot),
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      label: Text(l10n.plotSettingsAddWorkerButton),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _tenancyCard(AppLocalizations l10n, Plot plot, TenancyDetail detail) {
    final tenancy = detail.tenancy;
    final waiting = tenancy.status == TenancyStatus.waiting;
    final selfWorked = tenancy.workerAccountId == plot.ownerAccountId;
    final active = detail.activeRule;
    final pending = detail.pendingRule;
    final canChangeShare =
        !waiting &&
        !selfWorked &&
        tenancy.wageMode == WageMode.shareCrop &&
        pending == null;
    final shownRule = active ?? pending;

    return _SettingsCard(
      title: tenancy.workerName,
      lines: [
        if (waiting) l10n.plotsStatusWaitingWorker,
        if (tenancy.wageMode == WageMode.wage)
          l10n.plotsWageBadge
        else if (shownRule != null)
          l10n.plotSettingsShareLine(formatShareBp(shownRule.ownerShareBp)),
        if (!waiting && pending != null)
          pending.ownerApprovedAt == null
              ? l10n.plotSettingsShareWorkerAsks(
                  formatShareBp(pending.ownerShareBp),
                )
              : l10n.plotSettingsShareWaiting(
                  formatShareBp(pending.ownerShareBp),
                  tenancy.workerName,
                ),
      ],
      actions: [
        if (!waiting && pending != null && pending.ownerApprovedAt == null)
          FilledButton(
            key: Key('plot_settings_approve_${tenancy.id}'),
            onPressed: _busy ? null : () => _approveShare(pending),
            child: Text(
              l10n.plotSettingsApproveShare(
                formatShareBp(pending.ownerShareBp),
              ),
            ),
          ),
        if (canChangeShare)
          OutlinedButton(
            key: Key('plot_settings_share_${tenancy.id}'),
            onPressed: _busy ? null : () => _changeShare(detail),
            child: Text(l10n.plotsShareRuleChangeButton),
          ),
        if (!selfWorked)
          OutlinedButton(
            key: Key('plot_settings_invite_${tenancy.id}'),
            onPressed: _busy ? null : () => _invite(plot, tenancy),
            child: Text(
              tenancy.workerAccountId != null
                  ? l10n.plotSettingsDetachButton
                  : waiting
                  ? l10n.plotSettingsResendInviteButton
                  : l10n.plotSettingsInviteToAppButton,
            ),
          ),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final String title;
  final List<String> lines;
  final List<Widget> actions;

  const _SettingsCard({
    required this.title,
    required this.lines,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: AppTheme.cardGap),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleLarge),
            for (final line in lines) ...[
              const SizedBox(height: 4),
              Text(line, style: theme.textTheme.bodyLarge),
            ],
            for (final action in actions) ...[
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: action,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet body that stays above the keyboard and scrolls when text is big.
class _SheetFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SheetFrame({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}

class _AreaSheet extends StatefulWidget {
  final int currentAreaM2;

  const _AreaSheet({required this.currentAreaM2});

  @override
  State<_AreaSheet> createState() => _AreaSheetState();
}

class _AreaSheetState extends State<_AreaSheet> {
  final _area = TextEditingController();
  String? _reason;
  String? _error;

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  void _save(AppLocalizations l10n) {
    final areaM2 = parseHectaresToM2(_area.text);
    final reason = _reason;
    if (areaM2 == null || areaM2 <= 0) {
      setState(() => _error = l10n.plotSettingsAreaMissing);
    } else if (reason == null) {
      setState(() => _error = l10n.plotSettingsAreaReasonMissing);
    } else {
      Navigator.of(context).pop((areaM2: areaM2, reason: reason));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _SheetFrame(
      title: l10n.plotSettingsAreaQuestion,
      children: [
        Text(
          l10n.plotSettingsAreaExplain(
            formatM2AsHectares(widget.currentAreaM2),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('plot_settings_area_field'),
          controller: _area,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.plotsAreaLabel,
            hintText: l10n.plotsAreaHint,
          ),
        ),
        const SizedBox(height: 12),
        for (final reason in [
          l10n.plotSettingsAreaReasonTypo,
          l10n.plotSettingsAreaReasonAdded,
          l10n.plotSettingsAreaReasonSold,
        ])
          _ChoiceTile(
            label: reason,
            selected: _reason == reason,
            onTap: () => setState(() => _reason = reason),
          ),
        _ErrorText(_error),
        FilledButton(
          key: const Key('plot_settings_area_save'),
          onPressed: () => _save(l10n),
          child: Text(l10n.plotSettingsAreaSave),
        ),
      ],
    );
  }
}

/// Share choices from `UC-15`. There is no preselected value: the owner must
/// always choose.
class _SharePicker extends StatelessWidget {
  final int? selectedBp;
  final TextEditingController custom;
  final ValueChanged<int?> onSelected;

  const _SharePicker({
    required this.selectedBp,
    required this.custom,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (bp, label) in [
          (5000, l10n.plotsPresetHalf),
          (sharePresetThirdBp, l10n.plotsPresetThird),
          (2500, l10n.plotsPresetQuarter),
          (4000, l10n.plotsPresetTwoFifths),
        ])
          _ChoiceTile(
            key: Key('share_choice_$bp'),
            label: label,
            selected: selectedBp == bp,
            onTap: () {
              custom.clear();
              onSelected(bp);
            },
          ),
        TextField(
          key: const Key('share_custom_field'),
          controller: custom,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: l10n.plotsCustomPercentLabel),
          onChanged: (text) => onSelected(parsePercentToBp(text)),
        ),
      ],
    );
  }
}

class _ShareSheet extends StatefulWidget {
  final String workerName;
  final int? currentBp;
  final bool signedOnPaper;

  const _ShareSheet({
    required this.workerName,
    required this.currentBp,
    required this.signedOnPaper,
  });

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _custom = TextEditingController();
  int? _bp;
  String? _error;

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final current = widget.currentBp;
    return _SheetFrame(
      title: l10n.plotsStep3Question,
      children: [
        if (current != null)
          Text(l10n.plotSettingsShareLine(formatShareBp(current))),
        const SizedBox(height: 4),
        Text(
          widget.signedOnPaper
              ? l10n.plotSettingsPaperExplain(widget.workerName)
              : l10n.plotSettingsShareExplain(widget.workerName),
        ),
        const SizedBox(height: 12),
        _SharePicker(
          selectedBp: _bp,
          custom: _custom,
          onSelected: (bp) => setState(() => _bp = bp),
        ),
        const SizedBox(height: 12),
        _ErrorText(_error),
        FilledButton(
          key: const Key('plot_settings_share_save'),
          onPressed: () {
            final bp = _bp;
            if (bp == null) {
              setState(() => _error = l10n.plotsPercentRequiredError);
            } else if (bp == current) {
              setState(() => _error = l10n.plotSettingsShareSame);
            } else {
              Navigator.of(context).pop(bp);
            }
          },
          child: Text(
            widget.signedOnPaper
                ? l10n.plotSettingsPaperPhotoButton
                : l10n.plotSettingsShareSend(widget.workerName),
          ),
        ),
      ],
    );
  }
}

typedef _NewWorker = ({
  String name,
  WorkerSetupMode mode,
  WageMode wageMode,
  int ownerShareBp,
});

class _NewWorkerSheet extends StatefulWidget {
  const _NewWorkerSheet();

  @override
  State<_NewWorkerSheet> createState() => _NewWorkerSheetState();
}

class _NewWorkerSheetState extends State<_NewWorkerSheet> {
  final _name = TextEditingController();
  final _custom = TextEditingController();
  WorkerSetupMode _mode = WorkerSetupMode.withApp;
  WageMode _wage = WageMode.shareCrop;
  bool _askShare = false;
  int? _bp;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _custom.dispose();
    super.dispose();
  }

  void _next(AppLocalizations l10n) {
    if (!_askShare) {
      final nameMissing = _name.text.trim().isEmpty;
      setState(() {
        _error = nameMissing ? l10n.plotSettingsWorkerNameMissing : null;
        _askShare = !nameMissing;
      });
      return;
    }
    final bp = _wage == WageMode.wage ? shareFullOwnerBp : _bp;
    if (bp == null) {
      setState(() => _error = l10n.plotsPercentRequiredError);
      return;
    }
    Navigator.of(context).pop((
      name: _name.text.trim(),
      mode: _mode,
      wageMode: _wage,
      ownerShareBp: bp,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _SheetFrame(
      title: _askShare ? l10n.plotsStep3Question : l10n.plotsStep2Question,
      children: [
        if (!_askShare) ...[
          TextField(
            key: const Key('new_worker_name_field'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: l10n.plotsWorkerNameLabel),
          ),
          const SizedBox(height: 12),
          for (final (mode, label) in [
            (WorkerSetupMode.withApp, l10n.plotsWorkerModeWithApp),
            (WorkerSetupMode.noPhone, l10n.plotsWorkerModeNoPhone),
          ])
            _ChoiceTile(
              key: Key('new_worker_mode_${mode.name}'),
              label: label,
              selected: _mode == mode,
              onTap: () => setState(() => _mode = mode),
            ),
        ] else ...[
          _ChoiceTile(
            key: const Key('new_worker_wage'),
            label: l10n.plotsWageModeWage,
            selected: _wage == WageMode.wage,
            onTap: () => setState(() {
              _wage = WageMode.wage;
              _bp = null;
              _custom.clear();
            }),
          ),
          _SharePicker(
            selectedBp: _bp,
            custom: _custom,
            onSelected: (bp) => setState(() {
              _wage = WageMode.shareCrop;
              _bp = bp;
            }),
          ),
          const SizedBox(height: 12),
        ],
        _ErrorText(_error),
        FilledButton(
          key: const Key('new_worker_next'),
          onPressed: () => _next(l10n),
          child: Text(
            !_askShare
                ? l10n.plotsNextButton
                : _mode == WorkerSetupMode.withApp
                ? l10n.plotsSaveAndInviteButton
                : l10n.plotSettingsSaveWorkerButton,
          ),
        ),
        if (_askShare) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() {
              _askShare = false;
              _error = null;
            }),
            child: Text(l10n.plotsBackButton),
          ),
        ],
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 56,
      onTap: onTap,
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: selected ? AppTheme.primaryColor : null,
      ),
      title: Text(label),
    ),
  );
}

class _ErrorText extends StatelessWidget {
  final String? message;

  const _ErrorText(this.message);

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            message!,
            style: const TextStyle(
              color: AppTheme.errorColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
}
