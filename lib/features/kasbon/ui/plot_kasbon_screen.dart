import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/kasbon/ui/owner_kasbon_dialog.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PlotKasbonScreenArgs {
  final String tenancyId;
  final bool isOwner;
  final PlotKasbonSummary? preloadedSummary;
  final Future<String?> Function(PhotoOrigin origin)? onPickPhoto;

  const PlotKasbonScreenArgs({
    required this.tenancyId,
    required this.isOwner,
    this.preloadedSummary,
    this.onPickPhoto,
  });
}

/// Plot kasbon screen for both worker and plot owner (`UC-33-T3`, `T7`).
///
/// Key guarantees:
/// - Worker can NEVER see approve / reject / mark-handed-over buttons (`UC-33-T3`).
/// - Owner sees remaining balance ("Uang yang masih dipinjam"), limit, and
///   3-month average worker share.
/// - Agreement photos are optional (neutral "Tanpa foto kesepakatan" note, K9),
///   append-only even after receipt with sender & timestamp (K10), and show
///   KTP privacy reminder before capturing/attaching.
/// - Zero interest, penalty, or auto-deduction fields.
class PlotKasbonScreen extends ConsumerStatefulWidget {
  final PlotKasbonScreenArgs args;

  const PlotKasbonScreen({super.key, required this.args});

  @override
  ConsumerState<PlotKasbonScreen> createState() => _PlotKasbonScreenState();
}

class _PlotKasbonScreenState extends ConsumerState<PlotKasbonScreen> {
  PlotKasbonSummary? _summary;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.args.preloadedSummary != null) {
      _summary = widget.args.preloadedSummary;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider);
    try {
      final sum = await ref
          .read(kasbonRepositoryProvider)
          .loadPlotKasbonSummary(
            tenancyId: widget.args.tenancyId,
            viewerOwnerAccountId: widget.args.isOwner ? session?.accountId : null,
          );
      if (!mounted) return;
      setState(() {
        _summary = sum;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String _statusLabel(AppLocalizations l10n, KasbonStatus status) {
    return switch (status) {
      KasbonStatus.requested => l10n.kasbonStatusRequested,
      KasbonStatus.approved => l10n.kasbonStatusApproved,
      KasbonStatus.rejected => l10n.kasbonStatusRejected,
      KasbonStatus.cancelled => l10n.kasbonStatusCancelled,
      KasbonStatus.expired => l10n.kasbonStatusExpired,
      KasbonStatus.handedOver => l10n.kasbonStatusHandedOver,
      KasbonStatus.disputed => l10n.kasbonStatusDisputed,
      KasbonStatus.received => l10n.kasbonStatusReceived,
    };
  }

  Future<void> _openRequestDialog(PlotKasbonSummary summary) async {
    final l10n = AppLocalizations.of(context)!;
    final amountCtrl = TextEditingController();
    final purposeCtrl = TextEditingController();
    final installmentCtrl = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsedAmount = int.tryParse(
                amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
              ) ??
              0;
          final overLimit = isOverKasbonLimit(
            remainingKasbonRupiah: summary.remainingBalanceRupiah,
            requestedAmountRupiah: parsedAmount,
            limitRupiah: summary.limitRupiah,
          );
          return AlertDialog(
            title: Text(l10n.kasbonRequestButton),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    key: const Key('kasbon_request_amount_field'),
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.kasbonAmountLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (overLimit) ...[
                    const SizedBox(height: 6),
                    Chip(
                      key: const Key('kasbon_over_limit_badge'),
                      label: Text(l10n.kasbonOverLimitBadge),
                    ),
                  ],
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('kasbon_request_purpose_field'),
                    controller: purposeCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.kasbonPurposeLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('kasbon_request_installment_field'),
                    controller: installmentCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.kasbonInstallmentLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l10n.exportCancelButton),
              ),
              FilledButton(
                key: const Key('kasbon_request_submit_button'),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(l10n.pointsDialogSaveButton),
              ),
            ],
          );
        },
      ),
    );

    final amount = int.tryParse(
          amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    final purpose = purposeCtrl.text.trim();
    final installment = int.tryParse(
      installmentCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );

    if (submitted != true || amount <= 0 || purpose.isEmpty || !mounted) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(kasbonRepositoryProvider).requestPlotKasbon(
            tenancyId: summary.tenancyId,
            amountRupiah: amount,
            purpose: purpose,
            installmentRupiah: installment,
            actorAccountId: session?.accountId ?? 'worker-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.kasbonSavedMessage)),
      );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answerRequest(
    KasbonRecord record, {
    required bool approve,
    required bool partial,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    int? approvedAmount = record.requestedAmountRupiah;
    String? reason;

    if (approve && partial) {
      final ctrl = TextEditingController(
        text: record.requestedAmountRupiah.toString(),
      );
      approvedAmount = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.kasbonApprovePartialButton),
          content: TextField(
            key: const Key('kasbon_partial_amount_field'),
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.kasbonApproveAmountLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.exportCancelButton),
            ),
            FilledButton(
              key: const Key('kasbon_partial_confirm_button'),
              onPressed: () => Navigator.of(ctx).pop(
                int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')),
              ),
              child: Text(l10n.pointsDialogSaveButton),
            ),
          ],
        ),
      );
      if (approvedAmount == null || approvedAmount <= 0 || !mounted) return;
    } else if (!approve) {
      final ctrl = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.kasbonRejectButton),
          content: TextField(
            key: const Key('kasbon_reject_reason_field'),
            controller: ctrl,
            decoration: InputDecoration(
              labelText: l10n.kasbonRejectReasonLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.exportCancelButton),
            ),
            FilledButton(
              key: const Key('kasbon_reject_confirm_button'),
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: Text(l10n.pointsDialogSaveButton),
            ),
          ],
        ),
      );
      if (reason == null || reason.isEmpty || !mounted) return;
    }

    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(kasbonRepositoryProvider).answerPlotKasbon(
            kasbonId: record.id,
            approve: approve,
            approvedAmountRupiah: approve ? approvedAmount : null,
            reason: reason,
            actorAccountId: session?.accountId ?? 'owner-local',
          );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markHandedOver(KasbonRecord record) async {
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(kasbonRepositoryProvider).markHandedOver(
            kasbonId: record.id,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReceived(KasbonRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(kasbonRepositoryProvider).confirmReceived(
            kasbonId: record.id,
            actorAccountId: session?.accountId ?? 'worker-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.kasbonConfirmedMessage)),
      );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markDisputed(KasbonRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.kasbonDisputeButton),
        content: TextField(
          key: const Key('kasbon_dispute_reason_field'),
          controller: ctrl,
          decoration: InputDecoration(
            labelText: l10n.kasbonDisputeReasonLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.exportCancelButton),
          ),
          FilledButton(
            key: const Key('kasbon_dispute_confirm_button'),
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
      await ref.read(kasbonRepositoryProvider).markDisputedNotReceived(
            kasbonId: record.id,
            reason: reason,
            actorAccountId: session?.accountId ?? 'worker-local',
          );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addAgreementPhoto(
    PlotKasbonSummary summary,
    KasbonRecord record,
    PhotoOrigin origin,
  ) async {
    final path = widget.args.onPickPhoto != null
        ? await widget.args.onPickPhoto!(origin)
        : await ref.read(photoCaptureServiceProvider).captureAndQueue(
              table: 'foto_kesepakatan',
              rowId: record.id,
              fromCamera: origin == PhotoOrigin.camera,
            );
    if (path == null || path.isEmpty || !mounted) return;

    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(kasbonRepositoryProvider).addAgreementPhoto(
            kasbonId: record.id,
            plotId: summary.plotId,
            tenancyId: summary.tenancyId,
            photoPath: path,
            origin: origin,
            actorAccountId: session?.accountId ??
                (widget.args.isOwner ? 'owner-local' : 'worker-local'),
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openForgiveDialog(PlotKasbonSummary summary) async {
    final l10n = AppLocalizations.of(context)!;
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.kasbonForgiveButton),
        content: TextField(
          key: const Key('kasbon_forgive_reason_field'),
          controller: ctrl,
          decoration: InputDecoration(
            labelText: l10n.kasbonForgiveReasonLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.exportCancelButton),
          ),
          FilledButton(
            key: const Key('kasbon_forgive_confirm_button'),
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
      await ref.read(kasbonRepositoryProvider).forgiveKasbon(
            tenancyId: summary.tenancyId,
            amountRupiah: summary.remainingBalanceRupiah,
            reason: reason,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _takeEvidencePhoto() async {
    if (widget.args.onPickPhoto != null) {
      return widget.args.onPickPhoto!(PhotoOrigin.camera);
    }
    final photo = await pickPhotoOrExplain(
      context,
      () => ref.read(evidencePhotoPickerProvider).pick(fromCamera: true),
    );
    return photo?.localPath;
  }

  Future<void> _openOwnerRecordDialog(PlotKasbonSummary summary) async {
    final l10n = AppLocalizations.of(context)!;
    final entry = await showDialog<OwnerKasbonEntry>(
      context: context,
      builder: (_) => OwnerKasbonDialog(
        workerHasAccount: summary.workerHasAccount,
        tenancyIsActive: summary.tenancyIsActive,
        onTakePhoto: _takeEvidencePhoto,
      ),
    );
    if (entry == null || !mounted) return;
    final session = ref.read(sessionControllerProvider);
    final actor = session?.accountId ?? 'owner-local';
    final device = session?.deviceCode ?? 'local-hp';
    final repo = ref.read(kasbonRepositoryProvider);
    setState(() => _busy = true);
    try {
      switch (entry.kind) {
        case OwnerKasbonKind.newLoan:
          await repo.createOwnerInitiatedKasbon(
            tenancyId: summary.tenancyId,
            amountRupiah: entry.amountRupiah,
            purpose: entry.purpose,
            installmentRupiah: entry.installmentRupiah,
            actorAccountId: actor,
            deviceCode: device,
          );
        case OwnerKasbonKind.openingBalance:
          await repo.recordOpeningBalance(
            tenancyId: summary.tenancyId,
            amountRupiah: entry.amountRupiah,
            oldNotePhotoPath: entry.photoPath!,
            note: entry.purpose,
            installmentRupiah: entry.installmentRupiah,
            actorAccountId: actor,
            deviceCode: device,
          );
        case OwnerKasbonKind.paper:
          await repo.recordPaperKasbonForNoAccountWorker(
            tenancyId: summary.tenancyId,
            amountRupiah: entry.amountRupiah,
            purpose: entry.purpose,
            paperReceiptPhotoPath: entry.photoPath!,
            installmentRupiah: entry.installmentRupiah,
            actorAccountId: actor,
            deviceCode: device,
          );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.kasbonOwnerRecordedMessage)),
      );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelReceived(KasbonRecord record) async {
    final l10n = AppLocalizations.of(context)!;
    final reason = await askForText(
      context,
      title: l10n.kasbonCancelReceivedButton,
      label: l10n.kasbonCancelReceivedReasonLabel,
      missing: l10n.kasbonCancelReceivedMissing,
      button: l10n.pointsDialogSaveButton,
      fieldKey: const Key('kasbon_cancel_received_field'),
    );
    if (reason == null || !mounted) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref
          .read(kasbonRepositoryProvider)
          .cancelReceivedKasbonWithReversal(
            kasbonId: record.id,
            reason: reason,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.kasbonCancelReceivedMessage)),
      );
      if (widget.args.preloadedSummary == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final summary = _summary;

    return Scaffold(
      key: const Key('plot_kasbon_screen'),
      appBar: AppBar(title: Text(l10n.kasbonPlotTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : summary == null
                ? Center(child: Text(l10n.kasbonEmptyList))
                : ListView(
                    padding: const EdgeInsets.all(AppTheme.screenPadding),
                    children: [
                      Card(
                        key: const Key('kasbon_summary_card'),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${summary.plotName} • ${summary.workerName}',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 8),
                              Text(l10n.kasbonBalanceLabel),
                              Text(
                                formatRupiah(summary.remainingBalanceRupiah),
                                key: const Key('kasbon_balance_text'),
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                summary.limitRupiah != null
                                    ? l10n.kasbonLimitLabel(
                                        formatRupiah(summary.limitRupiah!),
                                      )
                                    : l10n.kasbonNoLimitLabel,
                              ),
                              if (widget.args.isOwner) ...[
                                const SizedBox(height: 4),
                                Text(
                                  l10n.kasbonAvgShare3mLabel(
                                    formatRupiah(
                                      summary.averageWorkerShare3MonthsRupiah,
                                    ),
                                  ),
                                  key: const Key('kasbon_avg_share_text'),
                                ),
                              ],
                              if (widget.args.isOwner &&
                                  summary.remainingBalanceRupiah > 0) ...[
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  key: const Key('kasbon_forgive_button'),
                                  onPressed: _busy
                                      ? null
                                      : () => _openForgiveDialog(summary),
                                  child: Text(l10n.kasbonForgiveButton),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                      if (!widget.args.isOwner && summary.tenancyIsActive) ...[
                        SizedBox(
                          height: AppTheme.primaryButtonMinHeight,
                          child: FilledButton.icon(
                            key: const Key('kasbon_open_request_button'),
                            onPressed: _busy
                                ? null
                                : () => _openRequestDialog(summary),
                            icon: const Icon(Icons.add),
                            label: Text(l10n.kasbonRequestButton),
                          ),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                      ],
                      if (widget.args.isOwner &&
                          (summary.tenancyIsActive ||
                              summary.workerHasAccount)) ...[
                        OutlinedButton.icon(
                          key: const Key('kasbon_owner_record_button'),
                          onPressed: _busy
                              ? null
                              : () => _openOwnerRecordDialog(summary),
                          icon: const Icon(Icons.add),
                          label: Text(l10n.kasbonOwnerRecordButton),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                      ],
                      if (summary.requests.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            l10n.kasbonEmptyList,
                            textAlign: TextAlign.center,
                          ),
                        )
                      else
                        for (final req in summary.requests)
                          _buildRequestCard(context, l10n, theme, summary, req),
                    ],
                  ),
      ),
    );
  }

  Widget _buildRequestCard(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    PlotKasbonSummary summary,
    KasbonRecord req,
  ) {
    final photos = summary.photosByKasbonId[req.id] ?? const [];
    final overLimit = req.status == KasbonStatus.requested &&
        isOverKasbonLimit(
          remainingKasbonRupiah: summary.remainingBalanceRupiah,
          requestedAmountRupiah: req.requestedAmountRupiah,
          limitRupiah: summary.limitRupiah,
        );

    return Card(
      key: Key('kasbon_item_${req.id}'),
      margin: const EdgeInsets.only(bottom: AppTheme.cardGap),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatRupiah(req.effectiveAmountRupiah),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (overLimit)
                  Chip(label: Text(l10n.kasbonOverLimitBadge)),
                if (req.agreementMethod == AgreementMethod.paper)
                  Chip(label: Text(l10n.kasbonPaperBadge)),
                if (req.isOpeningBalance)
                  Chip(label: Text(l10n.kasbonOpeningBalanceBadge)),
              ],
            ),
            const SizedBox(height: 4),
            Text(_statusLabel(l10n, req.status)),
            if (req.purpose != null && req.purpose!.isNotEmpty)
              Text(req.purpose!),
            if (req.answerReason != null && req.answerReason!.isNotEmpty)
              Text(req.answerReason!, style: theme.textTheme.bodySmall),
            const SizedBox(height: 10),

            // Owner-only approval & handover controls (NEVER shown to worker!)
            if (widget.args.isOwner &&
                req.status == KasbonStatus.requested) ...[
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: FilledButton(
                  key: Key('kasbon_approve_${req.id}'),
                  onPressed: _busy
                      ? null
                      : () => _answerRequest(req, approve: true, partial: false),
                  child: Text(l10n.kasbonApproveButton),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: Key('kasbon_approve_partial_${req.id}'),
                      onPressed: _busy
                          ? null
                          : () =>
                              _answerRequest(req, approve: true, partial: true),
                      child: Text(l10n.kasbonApprovePartialButton),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      key: Key('kasbon_reject_${req.id}'),
                      onPressed: _busy
                          ? null
                          : () => _answerRequest(
                                req,
                                approve: false,
                                partial: false,
                              ),
                      child: Text(l10n.kasbonRejectButton),
                    ),
                  ),
                ],
              ),
            ],
            if (widget.args.isOwner && req.status == KasbonStatus.approved) ...[
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: FilledButton(
                  key: Key('kasbon_handover_${req.id}'),
                  onPressed: _busy ? null : () => _markHandedOver(req),
                  child: Text(l10n.kasbonMarkHandedOverButton),
                ),
              ),
            ],

            if (widget.args.isOwner && req.status == KasbonStatus.received)
              OutlinedButton(
                key: Key('kasbon_cancel_received_${req.id}'),
                onPressed: _busy ? null : () => _cancelReceived(req),
                child: Text(l10n.kasbonCancelReceivedButton),
              ),

            // Worker-only receipt confirmation / dispute controls
            if (!widget.args.isOwner &&
                (req.status == KasbonStatus.handedOver ||
                    req.status == KasbonStatus.disputed)) ...[
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: FilledButton(
                  key: Key('kasbon_confirm_received_${req.id}'),
                  onPressed: _busy ? null : () => _confirmReceived(req),
                  child: Text(l10n.kasbonConfirmReceivedButton),
                ),
              ),
              if (req.status == KasbonStatus.handedOver) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  key: Key('kasbon_dispute_${req.id}'),
                  onPressed: _busy ? null : () => _markDisputed(req),
                  child: Text(l10n.kasbonDisputeButton),
                ),
              ],
            ],

            const Divider(height: 24),
            Text(
              l10n.kasbonPhotosSectionTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              l10n.kasbonKtpReminder,
              key: Key('kasbon_ktp_reminder_${req.id}'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            if (photos.isEmpty)
              Text(
                l10n.kasbonNoAgreementPhotoNote,
                key: Key('kasbon_no_photo_note_${req.id}'),
                style: theme.textTheme.bodyMedium,
              )
            else
              for (final ph in photos)
                ListTile(
                  key: Key('kasbon_photo_${ph.id}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    ph.origin == PhotoOrigin.camera
                        ? Icons.camera_alt_outlined
                        : Icons.photo_library_outlined,
                  ),
                  title: Text(ph.senderDisplayName ?? ph.createdBy),
                  subtitle: Text(
                    '${ph.createdAt} • ${ph.origin == PhotoOrigin.camera ? l10n.kasbonPhotoOriginCamera : l10n.kasbonPhotoOriginGallery}${ph.isPendingUpload ? ' • ${l10n.kasbonPhotoPendingUpload}' : ''}',
                  ),
                ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('kasbon_add_photo_camera_${req.id}'),
                    onPressed: _busy
                        ? null
                        : () => _addAgreementPhoto(
                              summary,
                              req,
                              PhotoOrigin.camera,
                            ),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(l10n.kasbonAddPhotoCameraButton),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('kasbon_add_photo_gallery_${req.id}'),
                    onPressed: _busy
                        ? null
                        : () => _addAgreementPhoto(
                              summary,
                              req,
                              PhotoOrigin.gallery,
                            ),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(l10n.kasbonAddPhotoGalleryButton),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
