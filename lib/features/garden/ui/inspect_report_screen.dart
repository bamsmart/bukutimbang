import 'package:bukutimbang/core/photo/evidence_photo.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/garden/domain/auto_checks.dart';
import 'package:bukutimbang/features/garden/domain/proof_status.dart';
import 'package:bukutimbang/features/oversight/data/oversight_repository.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// View-model passed to [InspectReportScreen] (`UC-18-T4`).
class InspectReportArgs {
  final String plotReceiptId;
  final String plotName;
  final bool isOwner;
  final ProofStatusResult proofStatus;
  final List<AutoCheckFinding> findings;
  final RemittanceRecord? pendingRemittance;
  final String? openInspectionId;
  final bool hasWorkerEnteredCollectorPhone;
  final bool isMarkedDuplicate;
  final RemittanceDeadlineEvaluation? deadline;

  /// Receipt photo, still on this phone or already in the private bucket.
  final String? photoPath;

  const InspectReportArgs({
    required this.plotReceiptId,
    required this.plotName,
    required this.isOwner,
    required this.proofStatus,
    this.findings = const [],
    this.pendingRemittance,
    this.openInspectionId,
    this.hasWorkerEnteredCollectorPhone = false,
    this.isMarkedDuplicate = false,
    this.deadline,
    this.photoPath,
  });
}

/// Report inspection & owner confirmation screen (`UC-18-T4`, `T8`, `T10`, `T11`).
///
/// Enforces:
/// - R13 status always rendered with BOTH icon + text (never color alone).
/// - Confirm/Undo/Dispute/Reject-explanation/Override-duplicate buttons ONLY
///   appear when `isOwner == true`.
/// - Worker NEVER sees `ownerOnly` findings (such as `acuan_harga` deviation).
/// - Reminds owner to verify actual bank account / cash before confirming.
class InspectReportScreen extends ConsumerStatefulWidget {
  final InspectReportArgs args;

  const InspectReportScreen({super.key, required this.args});

  @override
  ConsumerState<InspectReportScreen> createState() =>
      _InspectReportScreenState();
}

class _InspectReportScreenState extends ConsumerState<InspectReportScreen> {
  final _noteController = TextEditingController();
  bool _busy = false;
  String? _statusMessage;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _confirmReceived() async {
    final rem = widget.args.pendingRemittance;
    if (rem == null || !widget.args.isOwner) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(remittanceRepositoryProvider).confirmRemittanceReceived(
            remittanceId: rem.id,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      setState(() {
        _statusMessage = AppLocalizations.of(context)!.proofStatusVerified;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _undoConfirmation() async {
    final rem = widget.args.pendingRemittance;
    if (rem == null || !widget.args.isOwner) return;
    final reason = _noteController.text.trim();
    if (reason.isEmpty) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(remittanceRepositoryProvider).undoRemittanceConfirmation(
            remittanceId: rem.id,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
            reason: reason,
          );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _submitExplanation() async {
    final id = widget.args.openInspectionId;
    final text = _noteController.text.trim();
    if (id == null || text.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref.read(oversightRepositoryProvider).submitExplanation(
            inspectionId: id,
            explanation: text,
          );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _rejectExplanation() async {
    final id = widget.args.openInspectionId;
    final reason = _noteController.text.trim();
    if (id == null || !widget.args.isOwner || reason.isEmpty) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(oversightRepositoryProvider).rejectExplanation(
            inspectionId: id,
            actorAccountId: session?.accountId ?? 'owner-local',
            reason: reason,
          );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _overrideDuplicate() async {
    if (!widget.args.isOwner) return;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(remittanceRepositoryProvider).markDifferentSalesOverride(
            duplicatePlotReceiptId: widget.args.plotReceiptId,
            actorAccountId: session?.accountId ?? 'owner-local',
          );
      if (!mounted) return;
      setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.toString();
        _busy = false;
      });
    }
  }

  (IconData, String) _statusDisplay(AppLocalizations l10n, ProofStatus status) {
    return switch (status) {
      ProofStatus.needsInspection => (
          Icons.warning_amber_rounded,
          l10n.proofStatusNeedsInspection,
        ),
      ProofStatus.pricePending => (
          Icons.schedule,
          l10n.proofStatusPricePending,
        ),
      ProofStatus.verified => (
          Icons.verified,
          l10n.proofStatusVerified,
        ),
      ProofStatus.sufficientProof => (
          Icons.fact_check,
          l10n.proofStatusSufficientProof,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final args = widget.args;
    final (statusIcon, statusText) = _statusDisplay(
      l10n,
      args.proofStatus.status,
    );

    // Filter out owner-only findings (like `acuan_harga`) for worker view (K7)
    final visibleFindings = args.isOwner
        ? args.findings
        : args.findings.where((f) => !f.ownerOnly).toList();

    return Scaffold(
      key: const Key('inspect_report_screen'),
      appBar: AppBar(title: Text(l10n.inspectScreenTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    args.plotName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    key: const Key('proof_status_badge'),
                    children: [
                      Icon(statusIcon),
                      const SizedBox(width: 8),
                      Text(
                        statusText,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ],
                  ),
                  if (args.proofStatus.isPhotoStillUploading) ...[
                    const SizedBox(height: 6),
                    Text(l10n.proofPhotoUploadingLabel),
                  ],
                  if (args.proofStatus.overpaymentRupiah > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      l10n.remitOverpaymentNotice(
                        formatRupiah(args.proofStatus.overpaymentRupiah),
                      ),
                    ),
                  ],
                  if (args.deadline != null && args.deadline!.isLate) ...[
                    const SizedBox(height: 6),
                    Text(
                      l10n.remitLateBadge(args.deadline!.daysLate),
                      key: const Key('remit_late_badge'),
                    ),
                  ],
                  if (args.deadline != null &&
                      args.deadline!.shouldSuggestCallCollector) ...[
                    const SizedBox(height: 6),
                    Text(l10n.remitCallCollectorSuggestion),
                  ],
                ],
              ),
            ),
          ),
          if (args.photoPath?.trim().isNotEmpty ?? false) ...[
            const SizedBox(height: 8),
            EvidencePhoto(
              path: args.photoPath!.trim(),
              label: l10n.inspectReceiptPhotoLabel,
            ),
          ],
          if (args.hasWorkerEnteredCollectorPhone) ...[
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.phone_in_talk),
                title: Text(l10n.proofWorkerEnteredPhoneNote),
              ),
            ),
          ],
          for (final f in visibleFindings) ...[
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: Icon(
                  f.severity == AutoCheckSeverity.needsCheck
                      ? Icons.help_outline
                      : Icons.info_outline,
                ),
                title: Text(f.message),
              ),
            ),
          ],
          if (args.isOwner && args.pendingRemittance != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.inspectVerifyBankReminder,
                      key: const Key('verify_bank_reminder'),
                    ),
                    const SizedBox(height: 12),
                    if (args.pendingRemittance!.status !=
                        RemittanceStatus.received)
                      SizedBox(
                        height: 58,
                        child: FilledButton.icon(
                          key: const Key('owner_confirm_received_button'),
                          onPressed: _busy ? null : _confirmReceived,
                          icon: const Icon(Icons.check_circle),
                          label: Text(l10n.inspectConfirmReceivedButton),
                        ),
                      )
                    else
                      SizedBox(
                        height: 58,
                        child: OutlinedButton.icon(
                          key: const Key('owner_undo_confirm_button'),
                          onPressed: _busy ? null : _undoConfirmation,
                          icon: const Icon(Icons.undo),
                          label: Text(l10n.inspectUndoConfirmButton),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (args.openInspectionId != null ||
              (args.isOwner &&
                  args.pendingRemittance?.status ==
                      RemittanceStatus.received)) ...[
            const SizedBox(height: 16),
            TextField(
              key: const Key('inspect_note_field'),
              controller: _noteController,
              decoration: InputDecoration(
                labelText: args.isOwner
                    ? l10n.inspectUndoReasonLabel
                    : l10n.inspectExplainHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (!args.isOwner && args.openInspectionId != null)
              SizedBox(
                height: 58,
                child: FilledButton(
                  key: const Key('worker_explain_button'),
                  onPressed: _busy ? null : _submitExplanation,
                  child: Text(l10n.inspectExplainButton),
                ),
              ),
            if (args.isOwner && args.openInspectionId != null)
              SizedBox(
                height: 58,
                child: OutlinedButton(
                  key: const Key('owner_reject_explanation_button'),
                  onPressed: _busy ? null : _rejectExplanation,
                  child: Text(l10n.inspectRejectExplanationButton),
                ),
              ),
          ],
          if (args.isOwner && args.isMarkedDuplicate) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 58,
              child: OutlinedButton(
                key: const Key('owner_mark_different_sale_button'),
                onPressed: _busy ? null : _overrideDuplicate,
                child: Text(l10n.inspectMarkDifferentSaleButton),
              ),
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            Text(_statusMessage!),
          ],
        ],
      ),
    );
  }
}
