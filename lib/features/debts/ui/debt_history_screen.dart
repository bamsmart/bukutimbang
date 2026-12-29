import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/cash_ledger.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_link.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Optional photo capture hook for agreement photos (`UC-10-T6`, K5) so tests
/// and offline devices work without platform camera plugins.
abstract interface class AgreementPhotoPicker {
  Future<({String path, AgreementPhotoSource source})?> pickAgreementPhoto();
}

final agreementPhotoPickerProvider = Provider<AgreementPhotoPicker?>(
  (ref) => null,
);

/// Route arguments for [DebtHistoryScreen], [AddDebtScreen], and [PayDebtScreen].
class MemberDebtArgs {
  final String businessId;
  final String memberId;

  const MemberDebtArgs({
    required this.businessId,
    required this.memberId,
  });
}

/// Member debt balance, state (`normal`/`dipersoalkan`/`dibekukan`), and full
/// append-only history screen (`UC-10-T1`, `T2`, `T3`, `T4`, `T6`, `T7`).
class DebtHistoryScreen extends ConsumerStatefulWidget {
  final String businessId;
  final String memberId;

  const DebtHistoryScreen({
    super.key,
    required this.businessId,
    required this.memberId,
  });

  @override
  ConsumerState<DebtHistoryScreen> createState() => _DebtHistoryScreenState();
}

class _DebtHistoryScreenState extends ConsumerState<DebtHistoryScreen> {
  Member? _member;
  String _businessName = '';
  int _debtBalance = 0;
  int _depositBalance = 0;
  List<DebtEntry> _history = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider);
    final memberRepo = ref.read(memberRepositoryProvider);
    final debtRepo = ref.read(debtRepositoryProvider);

    final member = await memberRepo.getById(widget.memberId);
    final debtBalance = await debtRepo.getDebtBalance(
      businessId: widget.businessId,
      memberId: widget.memberId,
    );
    final depositBalance = await debtRepo.getDepositBalance(
      businessId: widget.businessId,
      memberId: widget.memberId,
    );
    final history = await debtRepo.listDebtHistory(
      businessId: widget.businessId,
      memberId: widget.memberId,
    );

    var businessName = '';
    if (session != null) {
      try {
        final biz = await ref
            .read(businessRepositoryProvider)
            .getPrimaryBusiness(session.accountId);
        businessName = biz?.name ?? '';
      } catch (_) {
        businessName = '';
      }
    }

    if (!mounted) return;
    setState(() {
      _member = member;
      _businessName = businessName;
      _debtBalance = debtBalance;
      _depositBalance = depositBalance;
      _history = history;
      _loading = false;
    });
  }

  Future<void> _openAddDebt() async {
    final changed = await context.push<bool>(
      addDebtRoute,
      extra: MemberDebtArgs(
        businessId: widget.businessId,
        memberId: widget.memberId,
      ),
    );
    if (changed == true && mounted) {
      await _load();
    }
  }

  Future<void> _openPayDebt() async {
    final changed = await context.push<bool>(
      payDebtRoute,
      extra: MemberDebtArgs(
        businessId: widget.businessId,
        memberId: widget.memberId,
      ),
    );
    if (changed == true && mounted) {
      await _load();
    }
  }

  Future<void> _openManageDebtState() async {
    final member = _member;
    final session = ref.read(sessionControllerProvider);
    if (member == null || session == null || _busy) return;

    final l10n = AppLocalizations.of(context)!;
    var selected = member.debtState;
    final heirController = TextEditingController(text: member.heir ?? '');
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final canSave =
              selected != DebtState.frozen ||
              heirController.text.trim().isNotEmpty;
          return AlertDialog(
            key: const Key('debt_state_dialog'),
            title: Text(l10n.debtManageStateTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<DebtState>(
                    segments: [
                      ButtonSegment(
                        value: DebtState.normal,
                        label: Text(l10n.debtStateNormal),
                      ),
                      ButtonSegment(
                        value: DebtState.disputed,
                        label: Text(l10n.debtStateDisputed),
                      ),
                      ButtonSegment(
                        value: DebtState.frozen,
                        label: Text(l10n.debtStateFrozen),
                      ),
                    ],
                    selected: {selected},
                    onSelectionChanged: (s) {
                      setDialogState(() => selected = s.first);
                    },
                  ),
                  if (selected == DebtState.frozen) ...[
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('debt_heir_field'),
                      controller: heirController,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.debtHeirFieldLabel,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('debt_state_reason_field'),
                    controller: reasonController,
                    decoration: InputDecoration(
                      labelText: l10n.debtStateReasonLabel,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l10n.actionCancel),
              ),
              FilledButton(
                key: const Key('debt_state_save_button'),
                onPressed: canSave ? () => Navigator.of(ctx).pop(true) : null,
                child: Text(l10n.debtStateSaveButton),
              ),
            ],
          );
        },
      ),
    );

    final heirText = heirController.text.trim();
    final reasonText = reasonController.text.trim();
    heirController.dispose();
    reasonController.dispose();

    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(debtRepositoryProvider).updateMemberDebtState(
        businessId: widget.businessId,
        memberId: widget.memberId,
        newState: selected,
        heirName: selected == DebtState.frozen ? heirText : null,
        reason: reasonText.isEmpty ? null : reasonText,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.debtStateSavedMessage)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReverse(DebtEntry entry) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _busy || !entry.canBeReversed) return;

    final l10n = AppLocalizations.of(context)!;
    final reasonController = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          key: const Key('debt_reverse_dialog'),
          title: Text(l10n.debtReverseDialogTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.debtReverseDialogBody),
              const SizedBox(height: 12),
              TextField(
                key: const Key('debt_reverse_reason_field'),
                controller: reasonController,
                onChanged: (_) => setDialogState(() {}),
                decoration: InputDecoration(
                  labelText: l10n.debtReverseReasonLabel,
                  hintText: l10n.debtReverseReasonHint,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.actionCancel),
            ),
            FilledButton(
              key: const Key('debt_reverse_confirm_button'),
              onPressed: reasonController.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(ctx).pop(reasonController.text.trim()),
              child: Text(l10n.debtReverseConfirmButton),
            ),
          ],
        ),
      ),
    );
    reasonController.dispose();

    if (reason == null || reason.isEmpty || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(debtRepositoryProvider).reverseDebtEntry(
        entryId: entry.id,
        reason: reason,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.debtReverseSuccess)),
      );
    } on AlreadyReversedException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.debtAlreadyReversedError)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addFollowUpPhoto(DebtEntry entry) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _busy) return;

    final picker = ref.read(agreementPhotoPickerProvider);
    final ({String path, AgreementPhotoSource source})? picked;
    if (picker != null) {
      picked = await picker.pickAgreementPhoto();
    } else {
      final capturedPath = await ref
          .read(photoCaptureServiceProvider)
          .captureAndQueue(
            table: 'foto_kesepakatan',
            rowId: entry.id,
            fromCamera: true,
          );
      picked = capturedPath != null
          ? (path: capturedPath, source: AgreementPhotoSource.camera)
          : null;
    }
    if (picked == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(debtRepositoryProvider).attachAgreementPhoto(
        businessId: widget.businessId,
        memberId: widget.memberId,
        ledgerEntryId: entry.id,
        localPhotoPath: picked.path,
        photoSource: picked.source,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      await _load();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.debtPhotoSavedMessage)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showAgreementPhotos(DebtEntry entry) async {
    final l10n = AppLocalizations.of(context)!;
    final paths = <String>[
      ...entry.agreementPhotos.map((p) => p.photoPath),
      if (entry.agreementPhotos.isEmpty &&
          entry.legacyPhotoPath != null &&
          entry.legacyPhotoPath!.isNotEmpty)
        entry.legacyPhotoPath!,
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('debt_photos_dialog'),
        title: Text(l10n.debtPhotosDialogTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final path in paths)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.photo_outlined,
                        color: AppTheme.primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(path)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.actionCancel),
          ),
        ],
      ),
    );
  }

  Future<void> _sendWhatsappDetail(DebtEntry entry) async {
    final member = _member;
    if (member == null || _busy) return;
    final l10n = AppLocalizations.of(context)!;

    final message = buildDebtWhatsappMessage(
      businessName: _businessName.isEmpty ? l10n.appName : _businessName,
      memberName: member.name,
      entryType: entry.type,
      entryAmountRupiah: entry.amountRupiah,
      dateYmd: extractYmdDate(entry.createdAt),
      remainingDebtRupiah: _debtBalance,
      dueDateYmd: entry.dueDateYmd,
      note: entry.note,
    );

    final channel = await ref.read(receiptShareLauncherProvider).shareReceipt(
      whatsappNumber: member.whatsappNumber,
      message: message,
    );
    if (!mounted) return;
    final snack = channel == ReceiptShareChannel.whatsapp
        ? l10n.debtSendDetailWaOpened
        : l10n.debtSendDetailWaFallback;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(snack)));
  }

  String _entryTypeLabel(AppLocalizations l10n, DebtEntry entry) {
    if (entry.isOpeningBalance) return l10n.debtTypeOpeningBalance;
    return switch (entry.type) {
      LedgerEntryType.newDebt => l10n.debtTypeNewDebt,
      LedgerEntryType.cashInstallment => l10n.debtTypeCashInstallment,
      LedgerEntryType.debtDeduction => l10n.debtTypeDebtDeduction,
      LedgerEntryType.reversal => l10n.debtTypeReversal,
      _ => l10n.debtTypeNewDebt,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final member = _member;

    return Scaffold(
      key: const Key('debt_history_screen'),
      appBar: AppBar(
        title: Text(
          member != null
              ? l10n.debtScreenTitle(member.name)
              : l10n.debtSectionTitle,
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Hero dark green balance card ────────────────────
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.darkGreenColor,
                        borderRadius: BorderRadius.circular(
                          AppTheme.numberCardRadius,
                        ),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.debtBalanceLabel,
                            style: const TextStyle(
                              color: AppTheme.onDarkGreenMutedColor,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              formatRupiah(_debtBalance),
                              key: const Key('debt_balance_value'),
                              style: const TextStyle(
                                color: AppTheme.onPrimaryColor,
                                fontSize: 36,
                                fontWeight: FontWeight.w800,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (_depositBalance > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              l10n.debtDepositBalanceLabel(
                                formatRupiah(_depositBalance),
                              ),
                              key: const Key('debt_deposit_balance_value'),
                              style: const TextStyle(
                                color: AppTheme.highlightAccentColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),

                    // ── Debt state card (`normal`/`dipersoalkan`/`dibekukan`)
                    if (member != null)
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _DebtStateChip(state: member.debtState),
                                  TextButton(
                                    key: const Key('debt_manage_state_button'),
                                    onPressed: _busy
                                        ? null
                                        : _openManageDebtState,
                                    child: Text(l10n.debtManageStateButton),
                                  ),
                                ],
                              ),
                              if (!shouldOfferAutoDebtDeduction(
                                member.debtState,
                              )) ...[
                                const SizedBox(height: 6),
                                Text(
                                  l10n.debtStateAutoDeductionOffHint,
                                  key: const Key('debt_auto_deduction_off_hint'),
                                  style: const TextStyle(
                                    color: AppTheme.warningTextColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (member.heir != null &&
                                  member.heir!.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  l10n.debtHeirLabel(member.heir!),
                                  key: const Key('debt_heir_display'),
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: AppTheme.cardGap),

                    // ── Action buttons (>= 58 dp) ───────────────────────
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            key: const Key('debt_add_button'),
                            onPressed: _busy ? null : _openAddDebt,
                            child: Text(l10n.debtAddButton),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('debt_pay_button'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(
                                double.infinity,
                                AppTheme.primaryButtonMinHeight,
                              ),
                            ),
                            onPressed: _busy ? null : _openPayDebt,
                            child: Text(l10n.debtPayButton),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // ── History list ────────────────────────────────────
                    Text(
                      l10n.debtHistoryTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    if (_history.isEmpty)
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            l10n.debtHistoryEmpty,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      )
                    else
                      for (final entry in _history) ...[
                        Card(
                          key: Key('debt_entry_${entry.id}'),
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _entryTypeLabel(l10n, entry),
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ),
                                    Text(
                                      '${entry.debtEffectRupiah >= 0 ? '+' : ''}${formatRupiah(entry.debtEffectRupiah)}',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: entry.debtEffectRupiah > 0
                                                ? AppTheme.errorColor
                                                : AppTheme.primaryColor,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  extractYmdDate(entry.createdAt),
                                  style: theme.textTheme.bodySmall,
                                ),
                                if (entry.dueDateYmd != null &&
                                    entry.dueDateYmd!.isNotEmpty)
                                  Text(
                                    l10n.debtDueDateLabel(entry.dueDateYmd!),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                if (entry.note != null &&
                                    entry.note!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    entry.note!,
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ],
                                if (entry.isReversed) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    l10n.debtReversedBadge,
                                    style: const TextStyle(
                                      color: AppTheme.warningTextColor,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (entry.hasAgreementPhotos)
                                      OutlinedButton.icon(
                                        key: Key(
                                          'debt_view_photos_${entry.id}',
                                        ),
                                        onPressed: () =>
                                            _showAgreementPhotos(entry),
                                        icon: const Icon(
                                          Icons.photo_library_outlined,
                                          size: 18,
                                        ),
                                        label: Text(
                                          l10n.debtViewPhotosButton(
                                            entry.agreementPhotos.isNotEmpty
                                                ? entry.agreementPhotos.length
                                                : 1,
                                          ),
                                        ),
                                      ),
                                    if (entry.type == LedgerEntryType.newDebt)
                                      TextButton.icon(
                                        key: Key(
                                          'debt_add_photo_${entry.id}',
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : () => _addFollowUpPhoto(entry),
                                        icon: const Icon(
                                          Icons.add_a_photo_outlined,
                                          size: 18,
                                        ),
                                        label: Text(
                                          l10n.debtAddFollowUpPhotoButton,
                                        ),
                                      ),
                                    TextButton.icon(
                                      key: Key('debt_send_wa_${entry.id}'),
                                      onPressed: _busy
                                          ? null
                                          : () => _sendWhatsappDetail(entry),
                                      icon: const Icon(
                                        Icons.share_outlined,
                                        size: 18,
                                      ),
                                      label: Text(l10n.debtSendDetailWaButton),
                                    ),
                                    if (entry.canBeReversed)
                                      TextButton.icon(
                                        key: Key('debt_reverse_${entry.id}'),
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppTheme.errorColor,
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : () => _confirmReverse(entry),
                                        icon: const Icon(
                                          Icons.undo_outlined,
                                          size: 18,
                                        ),
                                        label: Text(l10n.debtReverseButton),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                      ],
                  ],
                ),
              ),
      ),
    );
  }
}

class _DebtStateChip extends StatelessWidget {
  final DebtState state;

  const _DebtStateChip({required this.state});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final (label, bg, fg) = switch (state) {
      DebtState.normal => (
        l10n.debtStateNormal,
        AppTheme.lightGreenSurfaceColor,
        AppTheme.primaryColor,
      ),
      DebtState.disputed => (
        l10n.debtStateDisputed,
        AppTheme.warningBackgroundColor,
        AppTheme.warningTextColor,
      ),
      DebtState.frozen => (
        l10n.debtStateFrozen,
        AppTheme.errorBackgroundColor,
        AppTheme.errorColor,
      ),
    };
    return Container(
      key: const Key('debt_state_chip'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
  }
}
