import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SendRemittanceArgs {
  final String plotId;
  final String tenancyId;
  final String plotReceiptId;
  final int remainingOwnerShareRupiah;
  final OwnerBankAccount? preloadedBankAccount;

  /// Optional kasbon context for R17 installment offer (`UC-33-T4`, K4, K5).
  final int? preloadedRemainingKasbonRupiah;
  final int? preloadedAgreedInstallmentRupiah;
  final int? workerShareRupiah;

  /// Sale date of the receipt; null hides the collector payment date.
  final String? saleDateYmd;
  final String? collectorPaidOn;

  const SendRemittanceArgs({
    required this.plotId,
    required this.tenancyId,
    required this.plotReceiptId,
    required this.remainingOwnerShareRupiah,
    this.preloadedBankAccount,
    this.preloadedRemainingKasbonRupiah,
    this.preloadedAgreedInstallmentRupiah,
    this.workerShareRupiah,
    this.saleDateYmd,
    this.collectorPaidOn,
  });
}

/// Worker screen to send owner share remittance and/or kasbon installment
/// (`UC-18-T4`, `UC-18-T9`, `UC-33-T4`).
///
/// - Displays owner's bank account strictly from `rekening_pemilik` with
///   `"Baru diganti"` badge for 7 days.
/// - Offers R17 kasbon installment (`min(cicilan, sisa_kasbon, bagian_penggarap)`)
///   as an editable suggestion (NEVER auto-deducted; worker may edit to Rp0).
/// - Rejects installments exceeding remaining kasbon balance (K5).
/// - Supports share-only, installment-only (no receipt), or combined remittances.
class SendRemittanceScreen extends ConsumerStatefulWidget {
  final SendRemittanceArgs args;

  const SendRemittanceScreen({super.key, required this.args});

  @override
  ConsumerState<SendRemittanceScreen> createState() =>
      _SendRemittanceScreenState();
}

class _SendRemittanceScreenState extends ConsumerState<SendRemittanceScreen> {
  late final TextEditingController _amountController;
  late final TextEditingController _loanController;
  final _zeroReasonController = TextEditingController();
  final _collectorPaidController = TextEditingController();
  String? _collectorPaidError;
  String? _proofPath;
  RemittanceMethod _method = RemittanceMethod.transfer;
  OwnerBankAccount? _bankAccount;
  bool _loadingBank = true;
  int _remainingKasbonRupiah = 0;
  int _offeredInstallmentRupiah = 0;
  bool _submitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final paidOn = widget.args.collectorPaidOn;
    if (paidOn != null && paidOn.length >= 10) {
      _collectorPaidController.text = paidOn.substring(0, 10);
    }
    _remainingKasbonRupiah = widget.args.preloadedRemainingKasbonRupiah ?? 0;
    final agreed = widget.args.preloadedAgreedInstallmentRupiah ?? 0;
    final workerShare = widget.args.workerShareRupiah ??
        widget.args.remainingOwnerShareRupiah;
    _offeredInstallmentRupiah = calculateInstallmentOfferR17(
      agreedInstallmentRupiah: agreed,
      remainingKasbonRupiah: _remainingKasbonRupiah,
      workerShareRupiah: workerShare > 0 ? workerShare : _remainingKasbonRupiah,
    );

    final initialTotal =
        widget.args.remainingOwnerShareRupiah + _offeredInstallmentRupiah;
    _amountController = TextEditingController(
      text: initialTotal > 0 ? initialTotal.toString() : '',
    );
    _loanController = TextEditingController(
      text: _offeredInstallmentRupiah > 0
          ? _offeredInstallmentRupiah.toString()
          : '',
    );

    if (widget.args.preloadedBankAccount != null) {
      _bankAccount = widget.args.preloadedBankAccount;
      _loadingBank = false;
    } else {
      _loadBank();
    }
    if (widget.args.preloadedRemainingKasbonRupiah == null) {
      _loadKasbonOffer();
    }
  }

  Future<void> _loadBank() async {
    try {
      final acct = await ref
          .read(remittanceRepositoryProvider)
          .getLatestOwnerBankAccount(widget.args.plotId);
      if (!mounted) return;
      setState(() {
        _bankAccount = acct;
        _loadingBank = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingBank = false);
    }
  }

  Future<void> _loadKasbonOffer() async {
    try {
      final repo = ref.read(kasbonRepositoryProvider);
      final bal = await repo.getPlotKasbonBalance(widget.args.tenancyId);
      final agreed = await repo.getLatestAgreedInstallment(widget.args.tenancyId);
      if (!mounted) return;
      final workerShare = widget.args.workerShareRupiah ??
          widget.args.remainingOwnerShareRupiah;
      final offer = calculateInstallmentOfferR17(
        agreedInstallmentRupiah: agreed,
        remainingKasbonRupiah: bal,
        workerShareRupiah: workerShare > 0 ? workerShare : bal,
      );
      setState(() {
        _remainingKasbonRupiah = bal;
        _offeredInstallmentRupiah = offer;
        if (offer > 0 && _loanController.text.isEmpty) {
          _loanController.text = offer.toString();
          final newTotal = widget.args.remainingOwnerShareRupiah + offer;
          if (newTotal > 0) _amountController.text = newTotal.toString();
        }
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _amountController.dispose();
    _loanController.dispose();
    _zeroReasonController.dispose();
    _collectorPaidController.dispose();
    super.dispose();
  }

  Future<void> _pickProof({required bool fromCamera}) async {
    final photo = await pickPhotoOrExplain(
      context,
      () => ref.read(evidencePhotoPickerProvider).pick(fromCamera: fromCamera),
    );
    if (photo != null && mounted) setState(() => _proofPath = photo.localPath);
  }

  Future<void> _saveCollectorPaidDate() async {
    final l10n = AppLocalizations.of(context)!;
    final ymd = _collectorPaidController.text.trim();
    if (ymd.isNotEmpty && ymd.compareTo(widget.args.saleDateYmd!) < 0) {
      setState(
        () => _collectorPaidError = l10n.remitCollectorPaidBeforeSaleError,
      );
      return;
    }
    await ref
        .read(remittanceRepositoryProvider)
        .setCollectorPaymentDate(
          plotReceiptId: widget.args.plotReceiptId,
          receivedAtIso: ymd.isEmpty ? null : '${ymd}T00:00:00.000Z',
        );
    if (!mounted) return;
    setState(() => _collectorPaidError = null);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.remitCollectorPaidDateSaved)));
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final amount =
        int.tryParse(_amountController.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
        0;
    final forLoan =
        int.tryParse(_loanController.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
        0;
    if (amount <= 0 || forLoan < 0 || forLoan > amount) {
      setState(() => _errorText = l10n.debtAmountInvalidError);
      return;
    }
    if (forLoan > 0 &&
        _remainingKasbonRupiah > 0 &&
        forLoan > _remainingKasbonRupiah) {
      setState(
        () => _errorText = l10n.kasbonInstallmentExceedsBalanceError(
          formatRupiah(_remainingKasbonRupiah),
        ),
      );
      return;
    }

    final session = ref.read(sessionControllerProvider);
    final actorId = session?.accountId ?? 'worker-local';
    final deviceCode = session?.deviceCode ?? 'local-hp';
    final forShare = amount - forLoan;
    final zeroReason = _zeroReasonController.text.trim();

    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      await ref.read(remittanceRepositoryProvider).sendRemittance(
            plotId: widget.args.plotId,
            tenancyId: widget.args.tenancyId,
            actorAccountId: actorId,
            deviceCode: deviceCode,
            amountRupiah: amount,
            forLoanRupiah: forLoan,
            method: _method,
            proofPath: _proofPath,
            note: zeroReason.isNotEmpty ? zeroReason : null,
            receiptAllocations:
                (forShare > 0 && widget.args.plotReceiptId.isNotEmpty)
                    ? [
                        RemittanceReceiptAllocation(
                          plotReceiptId: widget.args.plotReceiptId,
                          amountRupiah: forShare,
                        ),
                      ]
                    : const [],
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.remitSentSuccess)),
      );
      Navigator.of(context).maybePop(true);
    } on LoanPaymentExceedsBalanceException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = l10n.kasbonInstallmentExceedsBalanceError(
          formatRupiah(e.remainingBalance),
        );
        _submitting = false;
      });
    } on DifferentOwnersRemittanceException {
      if (!mounted) return;
      setState(() {
        _errorText = l10n.remitDifferentOwnersError;
        _submitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorText = e.toString();
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final nowUtc = DateTime.parse(ref.watch(clockProvider).nowIsoUtc()).toUtc();
    final bank = _bankAccount;

    return Scaffold(
      key: const Key('send_remittance_screen'),
      appBar: AppBar(title: Text(l10n.remitScreenTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.account_balance),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.remitBankAccountTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (bank != null && bank.isRecentlyChanged(nowUtc))
                        Chip(
                          key: const Key('bank_recently_changed_badge'),
                          avatar: const Icon(Icons.new_releases, size: 18),
                          label: Text(l10n.remitBankRecentlyChangedBadge),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loadingBank)
                    const LinearProgressIndicator()
                  else if (bank == null)
                    Text(
                      l10n.remitBankAccountEmptyHint,
                      key: const Key('bank_account_empty_hint'),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${bank.bank} — ${bank.accountNumber}',
                          key: const Key('owner_bank_number_text'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(bank.accountHolderName),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (widget.args.remainingOwnerShareRupiah > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                formatRupiah(widget.args.remainingOwnerShareRupiah),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          if (widget.args.saleDateYmd != null &&
              widget.args.plotReceiptId.isNotEmpty) ...[
            AppDateField(
              key: const Key('remit_collector_paid_date_field'),
              controller: _collectorPaidController,
              label: l10n.remitCollectorPaidDateLabel,
              helperText: l10n.remitCollectorPaidDateHint,
              canClear: true,
              lastDate: ref.read(clockProvider).localToday(),
              onChanged: _saveCollectorPaidDate,
            ),
            if (_collectorPaidError != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _collectorPaidError!,
                  key: const Key('remit_collector_paid_error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
          ],
          if (_offeredInstallmentRupiah > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                l10n.kasbonInstallmentOfferHint(
                  formatRupiah(_offeredInstallmentRupiah),
                ),
                key: const Key('remit_kasbon_offer_hint'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          SegmentedButton<RemittanceMethod>(
            segments: [
              ButtonSegment(
                value: RemittanceMethod.transfer,
                label: Text(l10n.remitMethodTransfer),
                icon: const Icon(Icons.swap_horiz),
              ),
              ButtonSegment(
                value: RemittanceMethod.cash,
                label: Text(l10n.remitMethodCash),
                icon: const Icon(Icons.payments),
              ),
            ],
            selected: {_method},
            onSelectionChanged: (s) => setState(() => _method = s.first),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('remit_amount_field'),
            controller: _amountController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.remitAmountLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('remit_loan_field'),
            controller: _loanController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.remitForLoanLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_offeredInstallmentRupiah > 0) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('remit_zero_loan_reason_field'),
              controller: _zeroReasonController,
              decoration: InputDecoration(
                labelText: l10n.kasbonZeroInstallmentReasonLabel,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('remit_proof_camera_button'),
            onPressed: _submitting ? null : () => _pickProof(fromCamera: true),
            icon: const Icon(Icons.camera_alt_outlined),
            label: Text(l10n.remitProofCameraButton),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('remit_proof_gallery_button'),
            onPressed: _submitting ? null : () => _pickProof(fromCamera: false),
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(l10n.remitProofGalleryButton),
          ),
          if (_proofPath != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                key: const Key('remit_proof_attached_badge'),
                avatar: const Icon(Icons.check, size: 18),
                label: Text(l10n.photoAttachedLabel),
              ),
            ),
          ],
          if (_errorText != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorText!,
              key: const Key('remit_error_text'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            height: 58,
            child: FilledButton(
              key: const Key('remit_send_button'),
              onPressed: _submitting ? null : _submit,
              child: Text(l10n.remitSendButton),
            ),
          ),
        ],
      ),
    );
  }
}
