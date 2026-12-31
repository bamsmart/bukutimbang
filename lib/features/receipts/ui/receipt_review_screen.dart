import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/payments/data/payment_repository.dart';
import 'package:bukutimbang/features/payments/domain/payment_models.dart';
import 'package:bukutimbang/features/plots/data/plot_receipt_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/scan_plot_code_sheet.dart';
import 'package:bukutimbang/features/receipts/data/receipt_repository.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_link.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_chain_section.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_feedback_badge.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_share_card.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Pemeriksaan nota (draf) and Nota terkunci / harga menyusul / dibatalkan
/// screen (`UC-09`, `UC-11`, `UC-12`, `UC-13`).
class ReceiptReviewScreen extends ConsumerStatefulWidget {
  final String receiptId;

  const ReceiptReviewScreen({
    super.key,
    required this.receiptId,
  });

  @override
  ConsumerState<ReceiptReviewScreen> createState() =>
      _ReceiptReviewScreenState();
}

class _ReceiptReviewScreenState extends ConsumerState<ReceiptReviewScreen> {
  final _cardBoundaryKey = GlobalKey();
  final _replyController = TextEditingController();

  ReceiptDetail? _detail;
  List<Receipt> _chain = const [];
  ReceiptPaymentSummary? _paymentSummary;
  PlotCommodity _businessCommodity = PlotCommodity.rubber;
  List<PlotAllocationInput> _pendingPlotAllocations = const [];
  List<PlotReceiptRecord> _linkedPlotReceipts = const [];
  bool _memberHasPlotHistory = false;
  bool _confirmedNotSharePlot = false;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(receiptRepositoryProvider);
    final detail = await repo.getReceiptDetail(widget.receiptId);
    List<Receipt> chain = const [];
    ReceiptPaymentSummary? paymentSummary;
    var businessCommodity = PlotCommodity.rubber;
    List<PlotReceiptRecord> linkedPlots = const [];
    var memberHasPlotHistory = false;

    if (detail != null) {
      try {
        chain = await repo.getReceiptChain(widget.receiptId);
      } catch (_) {
        chain = const [];
      }

      try {
        final business = await ref
            .read(businessRepositoryProvider)
            .getBusinessById(detail.receipt.businessId);
        if (business != null) {
          businessCommodity = PlotCommodity.fromDbValue(
            business.commodity.dbValue,
          );
        }
      } catch (_) {}

      try {
        final plotLinkRepo = ref.read(plotReceiptRepositoryProvider);
        linkedPlots = await plotLinkRepo.listLinksForReceipt(widget.receiptId);
        if (detail.receipt.status == ReceiptStatus.draft) {
          memberHasPlotHistory = await plotLinkRepo.memberHasLinkedPlotHistory(
            detail.receipt.memberId,
          );
        }
      } catch (_) {}

      if (detail.receipt.status == ReceiptStatus.locked ||
          detail.receipt.status == ReceiptStatus.pricePending) {
        try {
          paymentSummary = await ref
              .read(paymentRepositoryProvider)
              .getReceiptPaymentSummary(widget.receiptId);
        } catch (_) {
          paymentSummary = null;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _detail = detail;
      _chain = chain;
      _paymentSummary = paymentSummary;
      _businessCommodity = businessCommodity;
      _linkedPlotReceipts = linkedPlots;
      _memberHasPlotHistory = memberHasPlotHistory;
      _loading = false;
    });
  }

  Future<List<PlotAllocationInput>?> _openPlotScanner() async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null) return null;

    final totalNetto = detail.lines.fold<int>(
      0,
      (s, l) => s + l.item.nettoGram,
    );
    final allPriced = detail.lines.every((l) => l.item.valueRupiah != null);
    final totalValue = allPriced
        ? detail.lines.fold<int>(0, (s, l) => s + (l.item.valueRupiah ?? 0)) +
              detail.receipt.adjustmentRupiah
        : null;

    return Navigator.of(context).push<List<PlotAllocationInput>>(
      MaterialPageRoute(
        builder: (_) => ScanPlotCodeSheet(
          businessCommodity: _businessCommodity,
          totalNettoGram: totalNetto,
          totalValueRupiah: totalValue,
          collectorAccountId: session.accountId,
          initialAllocations: _pendingPlotAllocations,
        ),
      ),
    );
  }

  Future<void> _selectPlotsBeforeLock() async {
    final picked = await _openPlotScanner();
    if (picked != null && mounted) {
      setState(() {
        _pendingPlotAllocations = picked;
        _confirmedNotSharePlot = false;
      });
    }
  }

  Future<void> _linkLockedReceiptRetroactively() async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null || _busy) return;

    final picked = await _openPlotScanner();
    if (picked == null || picked.isEmpty || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await ref
          .read(plotReceiptRepositoryProvider)
          .linkLockedReceiptToPlots(
            receiptId: detail.receipt.id,
            plotAllocations: picked,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      await _load();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final msg = result.debtDeductionExceededWorkerShare
          ? l10n.plotLinkDebtExceededWarning(
              formatRupiah(result.debtExcessRupiah),
            )
          : l10n.plotLinkRetroactiveSuccess;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Returns whether locking may go on.
  Future<bool> _confirmPlotOrigin() async {
    // UC-16-T2: If this member has previously sold from a share-crop plot and
    // no code has been scanned yet, ask "Dari kebun mana?" before locking.
    if (_pendingPlotAllocations.isEmpty &&
        _memberHasPlotHistory &&
        !_confirmedNotSharePlot) {
      final l10n = AppLocalizations.of(context)!;
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.plotOriginPromptTitle),
          content: Text(l10n.plotOriginPromptBody),
          actions: [
            TextButton(
              key: const Key('plot_origin_not_share_button'),
              onPressed: () => Navigator.of(ctx).pop('not_share'),
              child: Text(l10n.plotOriginNotSharePlotOption),
            ),
            FilledButton(
              key: const Key('plot_origin_scan_button'),
              onPressed: () => Navigator.of(ctx).pop('scan'),
              child: Text(l10n.plotOriginScanOption),
            ),
          ],
        ),
      );
      if (!mounted || choice == null) return false;
      if (choice == 'scan') {
        await _selectPlotsBeforeLock();
        return false;
      }
      // Saved locally on collector's device only; NEVER sent to plot owner.
      setState(() => _confirmedNotSharePlot = true);
    }
    return true;
  }

  Future<void> _lockReceipt() async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null || _busy) return;

    if (!await _confirmPlotOrigin() || !mounted) return;

    setState(() => _busy = true);
    try {
      final repo = ref.read(receiptRepositoryProvider);
      final locked = _pendingPlotAllocations.isNotEmpty
          ? await repo.lockReceiptWithPlots(
              receiptId: detail.receipt.id,
              actorAccountId: session.accountId,
              deviceCode: session.deviceCode,
              plotAllocations: _pendingPlotAllocations,
            )
          : await repo.lockReceipt(
              receiptId: detail.receipt.id,
              actorAccountId: session.accountId,
              deviceCode: session.deviceCode,
            );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.receiptLockedSuccess(locked.number))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _lockWithoutPrice() async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null || _busy) return;
    if (!await _confirmPlotOrigin() || !mounted) return;

    setState(() => _busy = true);
    try {
      final locked = await ref
          .read(receiptRepositoryProvider)
          .lockReceiptWithoutPrice(
            receiptId: detail.receipt.id,
            plotAllocations: _pendingPlotAllocations,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.receiptLockedSuccess(locked.number))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordAdvancePayment() async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null || _busy) return;

    final l10n = AppLocalizations.of(context)!;
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.pricePendingAdvanceDialogTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('advance_amount_field'),
              controller: amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: l10n.pricePendingAdvanceAmountLabel,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('advance_note_field'),
              controller: noteController,
              decoration: InputDecoration(
                labelText: l10n.paymentReceiverNoteLabel,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('advance_submit_button'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.paymentSubmitButton),
          ),
        ],
      ),
    );
    final rawAmount = int.tryParse(amountController.text.trim()) ?? 0;
    final note = noteController.text.trim();

    if (confirmed != true || rawAmount <= 0 || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(receiptRepositoryProvider).recordAdvancePayment(
        receiptId: detail.receipt.id,
        amountRupiah: rawAmount,
        note: note.isEmpty ? null : note,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.pricePendingAdvanceSaved)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelPaymentGroup(PaymentGroupSummary group) async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null || _busy) return;

    final l10n = AppLocalizations.of(context)!;
    // Dialog controllers are never disposed here: the dialog still uses them
    // while it animates out, and disposing early crashes the screen.
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.paymentCancelDialogTitle),
        content: TextField(
          key: const Key('cancel_payment_reason_field'),
          controller: reasonController,
          decoration: InputDecoration(
            labelText: l10n.paymentCancelReasonLabel,
            hintText: l10n.paymentCancelReasonHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('cancel_payment_confirm_button'),
            onPressed: () => Navigator.of(ctx).pop(reasonController.text.trim()),
            child: Text(l10n.paymentCancelConfirmButton),
          ),
        ],
      ),
    );

    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(paymentRepositoryProvider).cancelPaymentGroup(
        businessId: detail.receipt.businessId,
        paymentGroupOrRowId: group.groupId,
        reason: reason.isEmpty ? l10n.paymentCancelButton : reason,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.paymentCancelSuccess)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resolveOverpaid(OverpaymentAction action) async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(paymentRepositoryProvider)
          .resolveOverpaidReceipt(
            businessId: detail.receipt.businessId,
            receiptId: detail.receipt.id,
            action: action,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      ref.invalidate(collectorHomeDataProvider);
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareReceipt({String? overrideWhatsapp}) async {
    final session = ref.read(sessionControllerProvider);
    final detail = _detail;
    if (session == null || detail == null || _busy) return;

    setState(() => _busy = true);
    try {
      final created = await ref.read(receiptRepositoryProvider).createShareLink(
        businessId: detail.receipt.businessId,
        receiptId: detail.receipt.id,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final totalText = detail.receipt.totalValueRupiah != null
          ? formatRupiah(detail.receipt.totalValueRupiah!)
          : l10n.receiptPricePendingText;
      final message = buildReceiptShareMessage(
        businessName: detail.businessName,
        receiptNumber: detail.receipt.number,
        memberName: detail.memberName,
        totalKgText: formatKg(detail.receipt.totalNettoGram),
        totalRupiahText: totalText,
        shareUrl: created.shareUrl,
      );

      final channel = await ref.read(receiptShareLauncherProvider).shareReceipt(
        whatsappNumber: overrideWhatsapp ?? detail.memberWhatsapp,
        message: message,
        subject: detail.receipt.number,
      );
      if (!mounted) return;

      final feedback = switch (channel) {
        ReceiptShareChannel.whatsapp => l10n.receiptShareWhatsappOpened,
        ReceiptShareChannel.systemFallback => l10n.receiptShareFallbackUsed,
        ReceiptShareChannel.failed => l10n.receiptShareFailed,
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(feedback)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareToOtherNumber() async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    final number = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.receiptShareOtherNumberTitle),
        content: TextField(
          key: const Key('share_other_number_field'),
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            hintText: l10n.receiptShareOtherNumberHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('share_other_number_submit'),
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(l10n.receiptShareSendButton),
          ),
        ],
      ),
    );
    if (number != null && mounted) {
      await _shareReceipt(overrideWhatsapp: number);
    }
  }

  Future<void> _submitDisputeReply() async {
    final fb = _detail?.latestFeedback;
    final reply = _replyController.text.trim();
    if (fb == null || reply.isEmpty || _busy) return;

    setState(() => _busy = true);
    try {
      await ref.read(receiptRepositoryProvider).replyToDispute(
        feedbackId: fb.id,
        replyText: reply,
      );
      _replyController.clear();
      ref.invalidate(collectorHomeDataProvider);
      await _load();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.receiptReplySaved)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _paymentStatusLabel(AppLocalizations l10n, ReceiptPaymentStatus s) {
    return switch (s) {
      ReceiptPaymentStatus.unpaid => l10n.paymentStatusUnpaid,
      ReceiptPaymentStatus.partial => l10n.paymentStatusPartial,
      ReceiptPaymentStatus.paid => l10n.paymentStatusPaid,
      ReceiptPaymentStatus.overpaid => l10n.paymentStatusOverpaid,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final detail = _detail;
    final status = detail?.receipt.status;
    final isDraft = status == ReceiptStatus.draft;
    final isPricePending = status == ReceiptStatus.pricePending;
    final isLocked = status == ReceiptStatus.locked;
    final isCancelled = status == ReceiptStatus.cancelled;

    return Scaffold(
      key: const Key('receipt_review_screen'),
      appBar: AppBar(
        title: Text(
          isDraft ? l10n.receiptReviewTitle : l10n.receiptLockedTitle,
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : detail == null
                ? Center(child: Text(l10n.receiptNotFound))
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppTheme.screenPadding),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (isCancelled) ...[
                                Container(
                                  key: const Key('receipt_cancelled_banner'),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.errorBackgroundColor,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    detail.replacedByReceipt != null
                                        ? l10n.receiptReplacedBanner(
                                            detail.replacedByReceipt!.number,
                                          )
                                        : l10n.correctionStatusCancelled,
                                    style: const TextStyle(
                                      color: AppTheme.errorColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppTheme.cardGap),
                              ] else if (detail.replacedByReceipt != null) ...[
                                Container(
                                  key: const Key('receipt_replaced_banner'),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppTheme.warningBackgroundColor,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    l10n.receiptReplacedBanner(
                                      detail.replacedByReceipt!.number,
                                    ),
                                    style: const TextStyle(
                                      color: AppTheme.warningTextColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppTheme.cardGap),
                              ],

                              ReceiptShareCard(
                                detail: detail,
                                repaintBoundaryKey: _cardBoundaryKey,
                              ),
                              const SizedBox(height: AppTheme.cardGap),

                              if (_chain.length > 1) ...[
                                ReceiptChainSection(
                                  chain: _chain,
                                  currentReceiptId: detail.receipt.id,
                                  onSelectReceipt: (id) {
                                    if (id != detail.receipt.id) {
                                      context.push(
                                        receiptReviewRoute,
                                        extra: id,
                                      );
                                    }
                                  },
                                ),
                                const SizedBox(height: AppTheme.cardGap),
                              ],

                              if (_paymentSummary != null &&
                                  (isLocked || isPricePending)) ...[
                                _buildPaymentHistoryCard(
                                  context,
                                  l10n,
                                  theme,
                                  _paymentSummary!,
                                ),
                                const SizedBox(height: AppTheme.cardGap),
                              ],

                              if (!isDraft) ...[
                                // ── Feedback card (UC-09-T7, T8) ─────────
                                Card(
                                  margin: EdgeInsets.zero,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                l10n.receiptFeedbackSectionTitle,
                                                style:
                                                    theme.textTheme.titleMedium,
                                              ),
                                            ),
                                            ReceiptFeedbackBadge(
                                              key: const Key(
                                                'receipt_feedback_badge',
                                              ),
                                              status: detail.feedbackStatus,
                                            ),
                                          ],
                                        ),
                                        if (detail.latestFeedback?.message !=
                                            null) ...[
                                          const SizedBox(height: 10),
                                          Text(
                                            l10n.receiptFeedbackMemberReason(
                                              detail.latestFeedback!.message!,
                                            ),
                                            key: const Key(
                                              'receipt_dispute_reason_text',
                                            ),
                                            style: theme.textTheme.bodyLarge,
                                          ),
                                        ],
                                        if (detail.latestFeedback?.hasReply ??
                                            false) ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            l10n.receiptFeedbackCollectorReply(
                                              detail.latestFeedback!.reply!,
                                            ),
                                            key: const Key(
                                              'receipt_collector_reply_text',
                                            ),
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.textColor,
                                            ),
                                          ),
                                        ],
                                        if (detail.latestFeedback?.type ==
                                                ReceiptFeedbackType.disputed &&
                                            !(detail.latestFeedback?.hasReply ??
                                                false)) ...[
                                          const SizedBox(height: 12),
                                          TextField(
                                            key: const Key(
                                              'receipt_reply_field',
                                            ),
                                            controller: _replyController,
                                            maxLines: 2,
                                            onChanged: (_) => setState(() {}),
                                            decoration: InputDecoration(
                                              labelText:
                                                  l10n.receiptReplyFieldLabel,
                                              hintText:
                                                  l10n.receiptReplyFieldHint,
                                              filled: true,
                                              fillColor:
                                                  AppTheme.backgroundColor,
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          OutlinedButton(
                                            key: const Key(
                                              'receipt_reply_submit_button',
                                            ),
                                            onPressed: _busy ||
                                                    _replyController.text
                                                        .trim()
                                                        .isEmpty
                                                ? null
                                                : _submitDisputeReply,
                                            child: Text(l10n.receiptReplyButton),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // ── Bottom action bar (>= 58 dp primary button) ────
                      Padding(
                        padding: const EdgeInsets.all(AppTheme.screenPadding),
                        child: _buildBottomActions(
                          context,
                          l10n,
                          detail: detail,
                          isDraft: isDraft,
                          isPricePending: isPricePending,
                          isLocked: isLocked,
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildPaymentHistoryCard(
    BuildContext context,
    AppLocalizations l10n,
    ThemeData theme,
    ReceiptPaymentSummary summary,
  ) {
    return Card(
      key: const Key('receipt_payment_summary_card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    l10n.paymentHistorySectionTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  _paymentStatusLabel(l10n, summary.status),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${l10n.reportsTotalPaidLabel}: ${formatRupiah(summary.totalPaidRupiah)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (summary.remainingBillRupiah > 0)
              Text(
                '${l10n.reportsTotalUnpaidLabel}: ${formatRupiah(summary.remainingBillRupiah)}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (summary.totalValueRupiah != null &&
                summary.remainingBillRupiah < 0) ...[
              Text(
                l10n.paymentOverpaymentTitle(
                  formatRupiah(-summary.remainingBillRupiah),
                ),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.errorColor,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('overpaid_to_deposit_button'),
                onPressed: _busy
                    ? null
                    : () => _resolveOverpaid(OverpaymentAction.deposit),
                child: Text(l10n.paymentOverpaymentToDeposit),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('overpaid_to_debt_button'),
                onPressed: _busy
                    ? null
                    : () => _resolveOverpaid(OverpaymentAction.memberDebt),
                child: Text(l10n.paymentOverpaymentToDebt),
              ),
            ],
            const SizedBox(height: 10),
            if (summary.paymentGroups.isEmpty)
              Text(
                l10n.paymentHistoryEmpty,
                style: theme.textTheme.bodySmall,
              )
            else
              for (final group in summary.paymentGroups) ...[
                const Divider(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatRupiah(group.totalAppliedToReceipt),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              decoration: group.isCancelled
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          Text(
                            '${group.deviceCode} • ${formatLocalTimestamp(group.createdAt)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (group.isCancelled)
                      Text(
                        l10n.paymentCancelledBadge,
                        style: const TextStyle(
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    else
                      TextButton(
                        key: Key('cancel_payment_group_${group.groupId}'),
                        onPressed:
                            _busy ? null : () => _cancelPaymentGroup(group),
                        child: Text(l10n.paymentCancelButton),
                      ),
                  ],
                ),
              ],
          ],
        ),
      ),
    );
  }

  Future<void> _openCorrection() async {
    await context.push(receiptCorrectionRoute, extra: widget.receiptId);
    if (mounted) await _load();
  }

  Widget _buildBottomActions(
    BuildContext context,
    AppLocalizations l10n, {
    required ReceiptDetail detail,
    required bool isDraft,
    required bool isPricePending,
    required bool isLocked,
  }) {
    if (isDraft) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          OutlinedButton.icon(
            key: const Key('draft_scan_plot_button'),
            onPressed: _busy ? null : _selectPlotsBeforeLock,
            icon: const Icon(Icons.qr_code_scanner),
            label: Text(
              _pendingPlotAllocations.isEmpty
                  ? l10n.plotScanTitle
                  : '${l10n.plotLinkedSectionTitle}: ${_pendingPlotAllocations.map((e) => e.plotName).join(', ')}',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('lock_receipt_button'),
            onPressed: _busy ? null : _lockReceipt,
            icon: const Icon(Icons.lock_outline),
            label: Text(l10n.receiptLockButton),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('lock_price_pending_button'),
            onPressed: _busy ? null : _lockWithoutPrice,
            icon: const Icon(Icons.schedule_outlined),
            label: Text(l10n.pricePendingLockButton),
          ),
        ],
      );
    }

    if (isPricePending) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton.icon(
            key: const Key('fill_pending_price_button'),
            onPressed: _busy
                ? null
                : () async {
                    await context.push(
                      pricePendingListRoute,
                      extra: detail.receipt.businessId,
                    );
                    await _load();
                  },
            icon: const Icon(Icons.price_check_outlined),
            label: Text(l10n.pricePendingSubmitButton),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('give_advance_button'),
                  onPressed: _busy ? null : _recordAdvancePayment,
                  child: Text(l10n.pricePendingGiveAdvanceButton),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: const Key('share_receipt_button'),
                  onPressed: _busy ? null : _shareReceipt,
                  child: Text(l10n.receiptShareButton),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('correct_receipt_button'),
            onPressed: _busy ? null : _openCorrection,
            child: Text(l10n.correctionButton),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLocked &&
            (_paymentSummary == null ||
                _paymentSummary!.remainingBillRupiah > 0)) ...[
          FilledButton.icon(
            key: const Key('pay_receipt_button'),
            onPressed: _busy
                ? null
                : () async {
                    await context.push(
                      payReceiptRoute,
                      extra: detail.receipt.id,
                    );
                    await _load();
                  },
            icon: const Icon(Icons.payments_outlined),
            label: Text(l10n.paymentPayReceiptButton),
          ),
          const SizedBox(height: 8),
        ],
        FilledButton.icon(
          key: const Key('share_receipt_button'),
          onPressed: _busy ? null : _shareReceipt,
          icon: const Icon(Icons.share_outlined),
          label: Text(l10n.receiptShareButton),
        ),
        const SizedBox(height: 8),
        if (isLocked && _linkedPlotReceipts.isEmpty) ...[
          OutlinedButton.icon(
            key: const Key('retroactive_link_plot_button'),
            onPressed: _busy ? null : _linkLockedReceiptRetroactively,
            icon: const Icon(Icons.link_outlined),
            label: Text(l10n.plotLinkRetroactiveButton),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('share_receipt_other_number_button'),
                onPressed: _busy ? null : _shareToOtherNumber,
                child: Text(l10n.receiptShareOtherNumberButton),
              ),
            ),
            if (isLocked) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: const Key('correct_receipt_button'),
                  onPressed: _busy ? null : _openCorrection,
                  child: Text(l10n.correctionButton),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
