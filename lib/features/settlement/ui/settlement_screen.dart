import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/settlement/data/settlement_repository.dart';
import 'package:bukutimbang/features/settlement/domain/settlement_calculator.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SettlementScreenArgs {
  final String tenancyId;
  final bool isOwner;
  final String actorAccountId;
  final String deviceCode;

  const SettlementScreenArgs({
    required this.tenancyId,
    required this.isOwner,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Final settlement screen (`Penyelesaian akhir`, `UC-24-T3`, `T8`).
///
/// - Displays R14 breakdown (`sisa_bagian + penggantian - potong_pinjaman`).
/// - Requires BOTH owner and worker approval before tenancy finishes.
/// - Supports paper approval (`"Di kertas"` badge, representative name + photo).
/// - Allows recording disagreement (`belum_sepakat`) preserving objections.
class SettlementScreen extends ConsumerStatefulWidget {
  final SettlementScreenArgs args;
  final SettlementRecord? preloadedSettlement;
  final TenancyStatus? preloadedTenancyStatus;
  final Future<void> Function(AgreementMethod method, String? repName, String? photoPath)?
  onApproveOverride;

  const SettlementScreen({
    super.key,
    required this.args,
    this.preloadedSettlement,
    this.preloadedTenancyStatus,
    this.onApproveOverride,
  });

  @override
  ConsumerState<SettlementScreen> createState() => _SettlementScreenState();
}

class _SettlementScreenState extends ConsumerState<SettlementScreen> {
  SettlementRecord? _settlement;
  TenancyStatus _tenancyStatus = TenancyStatus.settling;
  bool _loading = true;
  final _repNameCtrl = TextEditingController();
  final _objectionCtrl = TextEditingController();
  String? _paperPhotoPath;

  @override
  void initState() {
    super.initState();
    if (widget.preloadedSettlement != null) {
      _settlement = widget.preloadedSettlement;
      _tenancyStatus = widget.preloadedTenancyStatus ?? TenancyStatus.settling;
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _repNameCtrl.dispose();
    _objectionCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final s = await ref
        .read(settlementRepositoryProvider)
        .getSettlement(widget.args.tenancyId);
    if (!mounted) return;
    setState(() {
      _settlement = s;
      if (s != null && s.isApprovedByBoth) {
        _tenancyStatus = TenancyStatus.finished;
      }
      _loading = false;
    });
  }

  Future<void> _takePaperPhoto() async {
    final photo = await pickPhotoOrExplain(
      context,
      () => ref.read(evidencePhotoPickerProvider).pick(fromCamera: true),
    );
    if (photo != null && mounted) {
      setState(() => _paperPhotoPath = photo.localPath);
    }
  }

  Future<void> _approve({required AgreementMethod method}) async {
    if (widget.onApproveOverride != null) {
      await widget.onApproveOverride!(
        method,
        method == AgreementMethod.paper ? _repNameCtrl.text.trim() : null,
        method == AgreementMethod.paper ? _paperPhotoPath : null,
      );
      return;
    }
    final res = await ref.read(settlementRepositoryProvider).approveSettlement(
      tenancyId: widget.args.tenancyId,
      asOwner: widget.args.isOwner,
      method: method,
      representativeName:
          method == AgreementMethod.paper ? _repNameCtrl.text.trim() : null,
      approvalPhotoPath:
          method == AgreementMethod.paper ? _paperPhotoPath : null,
      actorAccountId: widget.args.actorAccountId,
      deviceCode: widget.args.deviceCode,
    );
    if (!mounted) return;
    setState(() {
      _settlement = res.settlement;
      _tenancyStatus = res.tenancyStatus;
    });
  }

  Future<void> _recordDispute() async {
    if (_objectionCtrl.text.trim().isEmpty) return;
    final updated = await ref
        .read(settlementRepositoryProvider)
        .recordDisputeObjection(
          tenancyId: widget.args.tenancyId,
          partyLabel: widget.args.isOwner ? 'Pemilik' : 'Penggarap',
          objection: _objectionCtrl.text.trim(),
        );
    if (!mounted) return;
    _objectionCtrl.clear();
    setState(() {
      _settlement = updated;
      _tenancyStatus = TenancyStatus.disputed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final s = _settlement;

    return Scaffold(
      key: const Key('settlement_screen'),
      appBar: AppBar(title: Text(l10n.settlementScreenTitle)),
      body: _loading || s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    Chip(
                      key: const Key('settlement_status_chip'),
                      label: Text(
                        switch (_tenancyStatus) {
                          TenancyStatus.finished =>
                            l10n.settlementStatusFinished,
                          TenancyStatus.disputed =>
                            l10n.settlementStatusDisputed,
                          _ => l10n.settlementStatusSettling,
                        },
                      ),
                    ),
                    if (s.hasPaperApproval)
                      Chip(
                        key: const Key('settlement_paper_badge'),
                        label: Text(l10n.settlementPaperBadge),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _SettlementRow(
                          label: l10n.settlementRemainingShareLabel,
                          value: formatRupiah(s.remainingShareRupiah),
                        ),
                        _SettlementRow(
                          label: l10n.settlementReimbursementLabel,
                          value: formatRupiah(s.reimbursementRupiah),
                        ),
                        _SettlementRow(
                          label: l10n.settlementLoanTotalLabel,
                          value: formatRupiah(s.totalLoanRupiah),
                        ),
                        _SettlementRow(
                          label: l10n.settlementLoanDeductionLabel,
                          value: '-${formatRupiah(s.loanDeductionRupiah)}',
                        ),
                        const Divider(),
                        _SettlementRow(
                          key: const Key('settlement_final_amount_row'),
                          label: s.ownerPaysRupiah >= 0
                              ? l10n.settlementOwnerPaysLabel
                              : l10n.settlementWorkerPaysLabel,
                          value: formatRupiah(s.ownerPaysRupiah.abs()),
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.settlementBothMustApproveNote,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (s.objectionNote != null && s.objectionNote!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        s.objectionNote!,
                        key: const Key('settlement_objections_text'),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!s.isApprovedByBoth) ...[
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      key: const Key('settlement_approve_button'),
                      onPressed: () => _approve(method: AgreementMethod.app),
                      child: Text(l10n.settlementApproveButton),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('settlement_rep_name_field'),
                    controller: _repNameCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.settlementRepresentativeLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('settlement_paper_photo_button'),
                    onPressed: _takePaperPhoto,
                    icon: const Icon(Icons.camera_alt),
                    label: Text(
                      _paperPhotoPath != null
                          ? l10n.photoAttachedLabel
                          : l10n.settlementPaperPhotoButton,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const Key('settlement_paper_approve_button'),
                    onPressed: _paperPhotoPath != null &&
                            _repNameCtrl.text.trim().isNotEmpty
                        ? () => _approve(method: AgreementMethod.paper)
                        : null,
                    child: Text(l10n.settlementPaperApproveButton),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('settlement_objection_field'),
                    controller: _objectionCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.settlementObjectionLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const Key('settlement_dispute_button'),
                    onPressed: _recordDispute,
                    child: Text(l10n.settlementDisputeButton),
                  ),
                ],
              ],
            ),
    );
  }
}

class _SettlementRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _SettlementRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Text(
            value,
            style: bold
                ? Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)
                : Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
