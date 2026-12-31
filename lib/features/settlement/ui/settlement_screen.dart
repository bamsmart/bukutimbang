import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/app/widgets/ask_text_dialog.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/garden/data/garden_repository.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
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
  final bool preloadedWorkerOnPaper;
  final Future<void> Function(AgreementMethod method, String? repName, String? photoPath)?
  onApproveOverride;

  const SettlementScreen({
    super.key,
    required this.args,
    this.preloadedSettlement,
    this.preloadedTenancyStatus,
    this.preloadedWorkerOnPaper = false,
    this.onApproveOverride,
  });

  @override
  ConsumerState<SettlementScreen> createState() => _SettlementScreenState();
}

class _SettlementScreenState extends ConsumerState<SettlementScreen> {
  SettlementRecord? _settlement;
  TenancyStatus _tenancyStatus = TenancyStatus.settling;
  bool _loading = true;
  bool _paid = false;
  bool _workerOnPaper = false;
  List<HarvestRemainingSummary> _oldHarvests = const [];
  final _repNameCtrl = TextEditingController();
  final _objectionCtrl = TextEditingController();
  String? _paperPhotoPath;

  @override
  void initState() {
    super.initState();
    if (widget.preloadedSettlement != null) {
      _settlement = widget.preloadedSettlement;
      _workerOnPaper = widget.preloadedWorkerOnPaper;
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
    final repo = ref.read(settlementRepositoryProvider);
    final tenancyId = widget.args.tenancyId;
    final s = widget.args.isOwner
        ? await repo.refreshOpenSettlement(
            tenancyId: tenancyId,
            actorAccountId: widget.args.actorAccountId,
            deviceCode: widget.args.deviceCode,
          )
        : await repo.getSettlement(tenancyId);
    final status = await repo.getTenancyStatus(tenancyId);
    final onPaper =
        widget.args.isOwner && await repo.workerAgreesOnPaper(tenancyId);
    final paid = s != null && await repo.isSettlementPaid(s.id);
    final harvests = s == null || s.isApprovedByBoth
        ? const <HarvestRemainingSummary>[]
        : await ref
              .read(gardenRepositoryProvider)
              .listHarvestsWithRemaining(tenancyIds: [tenancyId]);
    if (!mounted) return;
    setState(() {
      _settlement = s;
      _paid = paid;
      _workerOnPaper = onPaper;
      _oldHarvests = harvests
          .where((h) => h.hasUnsoldBalance)
          .toList(growable: false);
      _tenancyStatus = s != null && s.isApprovedByBoth
          ? TenancyStatus.finished
          : status ?? TenancyStatus.settling;
      _loading = false;
    });
  }

  void _say(String text) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _editLoanDeduction(SettlementRecord s) async {
    final l10n = AppLocalizations.of(context)!;
    final text = await askForText(
      context,
      title: l10n.settlementEditLoanDeductionButton,
      label: l10n.settlementLoanDeductionFieldLabel,
      missing: l10n.settlementLoanDeductionMissing,
      button: l10n.pointsDialogSaveButton,
      fieldKey: const Key('settlement_loan_deduction_field'),
      digitsOnly: true,
    );
    final amount = text == null ? null : int.tryParse(text);
    if (amount == null || !mounted) return;
    if (amount > s.totalLoanRupiah) {
      _say(l10n.settlementLoanDeductionTooMuch);
      return;
    }
    final updated = await ref
        .read(settlementRepositoryProvider)
        .updateLoanDeduction(
          tenancyId: widget.args.tenancyId,
          loanDeductionRupiah: amount,
        );
    if (!mounted) return;
    setState(() => _settlement = updated);
    _say(l10n.settlementLoanDeductionSaved);
  }

  Future<void> _recordPayment() async {
    final l10n = AppLocalizations.of(context)!;
    final source = await showDialog<LedgerSource>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.settlementPaymentHowTitle),
        children: [
          SimpleDialogOption(
            key: const Key('settlement_pay_cash'),
            padding: const EdgeInsets.all(20),
            onPressed: () => Navigator.of(ctx).pop(LedgerSource.cash),
            child: Text(l10n.settlementPaymentCash),
          ),
          SimpleDialogOption(
            key: const Key('settlement_pay_transfer'),
            padding: const EdgeInsets.all(20),
            onPressed: () => Navigator.of(ctx).pop(LedgerSource.transfer),
            child: Text(l10n.settlementPaymentTransfer),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    await ref
        .read(settlementRepositoryProvider)
        .recordSettlementPayment(
          tenancyId: widget.args.tenancyId,
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
          source: source,
        );
    if (!mounted) return;
    setState(() => _paid = true);
  }

  Future<void> _sellOldHarvest(HarvestRemainingSummary h) async {
    final l10n = AppLocalizations.of(context)!;
    final sale = await showDialog<_OldHarvestSale>(
      context: context,
      builder: (_) => _OldHarvestSaleDialog(
        today: ref.read(clockProvider).localToday(),
        harvestDateYmd: h.harvest.timeIso.substring(0, 10),
      ),
    );
    if (sale == null || !mounted) return;
    final result = await ref
        .read(settlementRepositoryProvider)
        .recordPostStopSaleOfOldHarvest(
          harvestId: h.harvest.id,
          saleDateYmd: sale.dateYmd,
          collectorName: sale.collectorName,
          nettoGram: sale.nettoGram,
          pricePerKg: sale.pricePerKg,
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
        );
    if (!mounted) return;
    _say(
      l10n.settlementOldHarvestSaved(
        formatRupiah(result.ownerShareRupiah),
        formatRupiah(result.workerShareRupiah),
      ),
    );
    await _load();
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
      // On paper the owner records the worker side, never their own.
      asOwner: widget.args.isOwner && method != AgreementMethod.paper,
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
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : s == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.settlementNotFoundText,
                  key: const Key('settlement_not_found_text'),
                  textAlign: TextAlign.center,
                ),
              ),
            )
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
                if (widget.args.isOwner &&
                    !s.isApprovedByBoth &&
                    s.totalLoanRupiah > 0) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const Key('settlement_edit_loan_button'),
                    onPressed: () => _editLoanDeduction(s),
                    child: Text(l10n.settlementEditLoanDeductionButton),
                  ),
                ],
                if (_oldHarvests.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    l10n.settlementOldHarvestTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(l10n.settlementOldHarvestNote),
                  for (final h in _oldHarvests)
                    Card(
                      key: Key('old_harvest_${h.harvest.id}'),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              h.harvest.fieldWeightGram == null
                                  ? l10n.settlementOldHarvestRowNoWeight(
                                      h.harvest.timeIso.substring(0, 10),
                                    )
                                  : l10n.settlementOldHarvestRow(
                                      h.harvest.timeIso.substring(0, 10),
                                      formatKg(h.remainingGram),
                                    ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              key: Key('sell_old_harvest_${h.harvest.id}'),
                              onPressed: () => _sellOldHarvest(h),
                              child: Text(l10n.settlementOldHarvestSellButton),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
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
                if (s.isApprovedByBoth && _paid)
                  Text(
                    l10n.settlementPaymentRecorded,
                    key: const Key('settlement_paid_text'),
                    style: Theme.of(context).textTheme.titleMedium,
                  )
                else if (s.isApprovedByBoth && widget.args.isOwner)
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      key: const Key('settlement_record_payment_button'),
                      onPressed: _recordPayment,
                      child: Text(l10n.settlementRecordPaymentButton),
                    ),
                  ),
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
                  if (_workerOnPaper && !s.isWorkerApproved) ...[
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
                  ],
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

class _OldHarvestSale {
  final String dateYmd;
  final String collectorName;
  final int nettoGram;
  final int pricePerKg;

  const _OldHarvestSale({
    required this.dateYmd,
    required this.collectorName,
    required this.nettoGram,
    required this.pricePerKg,
  });
}

class _OldHarvestSaleDialog extends StatefulWidget {
  final DateTime today;
  final String harvestDateYmd;

  const _OldHarvestSaleDialog({
    required this.today,
    required this.harvestDateYmd,
  });

  @override
  State<_OldHarvestSaleDialog> createState() => _OldHarvestSaleDialogState();
}

class _OldHarvestSaleDialogState extends State<_OldHarvestSaleDialog> {
  late final _date = TextEditingController(text: formatYmdUtc(widget.today));
  final _collector = TextEditingController();
  final _weight = TextEditingController();
  final _price = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _date.dispose();
    _collector.dispose();
    _weight.dispose();
    _price.dispose();
    super.dispose();
  }

  void _save() {
    final l10n = AppLocalizations.of(context)!;
    final gram = parseKgToGram(_weight.text);
    final price = int.tryParse(_price.text.replaceAll('.', '').trim());
    if (_collector.text.trim().isEmpty ||
        gram == null ||
        gram <= 0 ||
        price == null ||
        price <= 0) {
      setState(() => _error = l10n.settlementOldHarvestIncomplete);
      return;
    }
    if (_date.text.compareTo(widget.harvestDateYmd) < 0) {
      setState(() => _error = l10n.settlementOldHarvestTooEarly);
      return;
    }
    Navigator.of(context).pop(
      _OldHarvestSale(
        dateYmd: _date.text,
        collectorName: _collector.text.trim(),
        nettoGram: gram,
        pricePerKg: price,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.settlementOldHarvestSellButton),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDateField(
              key: const Key('old_harvest_date_field'),
              controller: _date,
              label: l10n.settlementOldHarvestDateLabel,
              lastDate: widget.today,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('old_harvest_collector_field'),
              controller: _collector,
              decoration: InputDecoration(
                labelText: l10n.settlementOldHarvestCollectorLabel,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('old_harvest_weight_field'),
              controller: _weight,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: l10n.settlementOldHarvestWeightLabel,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('old_harvest_price_field'),
              controller: _price,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.settlementOldHarvestPriceLabel,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const Key('old_harvest_error_text'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('old_harvest_save_button'),
          onPressed: _save,
          child: Text(l10n.pointsDialogSaveButton),
        ),
      ],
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
