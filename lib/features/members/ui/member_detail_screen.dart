import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/debts/ui/debt_history_screen.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/members/ui/members_list_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Route arguments for [MemberDetailScreen].
class MemberDetailArgs {
  final String businessId;
  final String memberId;

  const MemberDetailArgs({
    required this.businessId,
    required this.memberId,
  });
}

/// Detail, invite, unlink, deactivate, and edit screen for a single member.
class MemberDetailScreen extends ConsumerStatefulWidget {
  final String businessId;
  final String memberId;

  const MemberDetailScreen({
    super.key,
    required this.businessId,
    required this.memberId,
  });

  @override
  ConsumerState<MemberDetailScreen> createState() => _MemberDetailScreenState();
}

class _MemberDetailScreenState extends ConsumerState<MemberDetailScreen> {
  final _nameController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _whatsappController = TextEditingController();

  Member? _member;
  String? _linkedAccountName;
  MemberBalanceSummary _balance = const MemberBalanceSummary();
  List<Member> _duplicateMatches = const [];
  bool _loading = true;
  bool _saving = false;
  bool _didMutate = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _whatsappController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(memberRepositoryProvider);
    final member = await repo.getById(widget.memberId);
    String? linkedName;
    var balance = const MemberBalanceSummary();

    if (member != null) {
      _nameController.text = member.name;
      _nicknameController.text = member.nickname ?? '';
      _whatsappController.text = member.whatsappNumber ?? '';
      if (member.accountId != null) {
        linkedName = await repo.getLinkedAccountName(member.accountId!);
      }
      balance = await repo.getMemberBalanceSummary(
        businessId: widget.businessId,
        memberId: member.id,
      );
    }

    if (!mounted) return;
    setState(() {
      _member = member;
      _linkedAccountName = linkedName;
      _balance = balance;
      _loading = false;
    });
  }

  Future<void> _checkDuplicateName(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (_duplicateMatches.isNotEmpty) {
        setState(() => _duplicateMatches = const []);
      }
      return;
    }

    final check = await ref.read(memberRepositoryProvider).findDuplicateNames(
      businessId: widget.businessId,
      name: trimmed,
      excludeMemberId: widget.memberId,
    );
    if (!mounted) return;
    if (_nameController.text.trim() != trimmed) return;
    setState(() => _duplicateMatches = check.matchingMembers);
  }

  Future<void> _saveChanges() async {
    final session = ref.read(sessionControllerProvider);
    final member = _member;
    if (session == null || member == null || _saving) return;

    final validation = validateMemberInput(
      name: _nameController.text,
      nickname: _nicknameController.text,
      hasDuplicateName: _duplicateMatches.isNotEmpty,
    );
    if (!validation.isValid) return;

    setState(() => _saving = true);
    try {
      final cleanNickname = normalizeOptionalText(_nicknameController.text);
      final cleanWa = normalizeWhatsappNumber(_whatsappController.text);

      final updated = await ref.read(memberRepositoryProvider).updateMember(
        memberId: member.id,
        businessId: widget.businessId,
        name: _nameController.text,
        nickname: cleanNickname,
        clearNickname: cleanNickname == null,
        whatsappNumber: cleanWa,
        clearWhatsappNumber: cleanWa == null,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      setState(() {
        _member = updated;
        _didMutate = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.memberDetailSavedMessage)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _inviteViaWhatsapp() async {
    final session = ref.read(sessionControllerProvider);
    final member = _member;
    if (session == null || member == null || _saving) return;

    setState(() => _saving = true);
    try {
      final created = await ref
          .read(memberRepositoryProvider)
          .createMemberInvitation(
            memberId: member.id,
            businessId: widget.businessId,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      if (!mounted) return;

      final l10n = AppLocalizations.of(context)!;
      final message = l10n.memberDetailInviteMessage(
        member.name,
        created.inviteUrl.toString(),
      );
      await ref.read(whatsappLauncherProvider).openInvite(
        whatsappNumber: member.whatsappNumber,
        message: message,
      );

      final refreshed = await ref
          .read(memberRepositoryProvider)
          .getById(member.id);
      if (!mounted) return;
      setState(() {
        _member = refreshed ?? member;
        _didMutate = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.memberDetailInviteCreated)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmUnlinkAccount() async {
    final session = ref.read(sessionControllerProvider);
    final member = _member;
    if (session == null || member == null || _saving) return;

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.memberDetailUnlinkTitle),
        content: Text(l10n.memberDetailUnlinkBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('confirm_unlink_account_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.memberDetailUnlinkConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      final updated = await ref.read(memberRepositoryProvider).unlinkAccount(
        memberId: member.id,
        businessId: widget.businessId,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      setState(() {
        _member = updated;
        _linkedAccountName = null;
        _didMutate = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.memberDetailUnlinkedMessage)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDeactivateMember() async {
    final session = ref.read(sessionControllerProvider);
    final member = _member;
    if (session == null || member == null || _saving) return;

    final balance = await ref
        .read(memberRepositoryProvider)
        .getMemberBalanceSummary(
          businessId: widget.businessId,
          memberId: member.id,
        );
    if (!mounted) return;
    setState(() => _balance = balance);

    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.memberDetailDeactivateTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (balance.hasOutstandingBalance) ...[
              Text(l10n.memberDetailDeactivateBalanceWarning),
              const SizedBox(height: 10),
              if (balance.debtRupiah > 0)
                Text(
                  l10n.memberDetailBalanceDebt(
                    formatRupiah(balance.debtRupiah),
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              if (balance.depositRupiah > 0)
                Text(
                  l10n.memberDetailBalanceDeposit(
                    formatRupiah(balance.depositRupiah),
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              if (balance.unpaidHarvestRupiah > 0)
                Text(
                  l10n.memberDetailBalanceUnpaid(
                    balance.unpaidReceiptCount,
                    formatRupiah(balance.unpaidHarvestRupiah),
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
            ] else
              Text(l10n.memberDetailDeactivateBody),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('confirm_deactivate_member_button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
              foregroundColor: AppTheme.onErrorColor,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.memberDetailDeactivateConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      final updated = await ref
          .read(memberRepositoryProvider)
          .deactivateMember(
            memberId: member.id,
            businessId: widget.businessId,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      if (!mounted) return;
      setState(() {
        _member = updated;
        _didMutate = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.memberDetailDeactivatedMessage)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final member = _member;
    final validation = validateMemberInput(
      name: _nameController.text,
      nickname: _nicknameController.text,
      hasDuplicateName: _duplicateMatches.isNotEmpty,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          context.pop(_didMutate);
        }
      },
      child: Scaffold(
        key: const Key('member_detail_screen'),
        appBar: AppBar(title: Text(l10n.memberDetailTitle)),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : member == null
                  ? Center(
                      child: Text(
                        l10n.memberDetailNotFound,
                        style: theme.textTheme.bodyLarge,
                      ),
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(
                              AppTheme.screenPadding,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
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
                                            Text(
                                              l10n.memberDetailStatusLabel,
                                              style:
                                                  theme.textTheme.titleMedium,
                                            ),
                                            MemberStatusBadge(member: member),
                                          ],
                                        ),
                                        if (member.accountId != null) ...[
                                          const SizedBox(height: 10),
                                          Text(
                                            l10n.memberDetailLinkedAccountLabel(
                                              _linkedAccountName ??
                                                  member.accountId!,
                                            ),
                                            key: const Key(
                                              'linked_account_label',
                                            ),
                                            style: theme.textTheme.bodyMedium,
                                          ),
                                          const SizedBox(height: 10),
                                          OutlinedButton.icon(
                                            key: const Key(
                                              'unlink_account_button',
                                            ),
                                            onPressed: _saving
                                                ? null
                                                : _confirmUnlinkAccount,
                                            icon: const Icon(Icons.link_off),
                                            label: Text(
                                              l10n.memberDetailUnlinkButton,
                                            ),
                                          ),
                                        ] else if (member.isActive) ...[
                                          const SizedBox(height: 12),
                                          OutlinedButton.icon(
                                            key: const Key(
                                              'invite_member_button',
                                            ),
                                            onPressed: _saving
                                                ? null
                                                : _inviteViaWhatsapp,
                                            icon: const Icon(
                                              Icons.share_outlined,
                                            ),
                                            label: Text(
                                              member.invitationStatus ==
                                                      InvitationStatus.invited
                                                  ? l10n
                                                      .memberDetailResendInviteButton
                                                  : l10n
                                                      .memberDetailInviteButton,
                                            ),
                                          ),
                                        ],
                                        if (_balance.hasOutstandingBalance) ...[
                                          const SizedBox(height: 12),
                                          if (_balance.debtRupiah > 0)
                                            Text(
                                              l10n.memberDetailBalanceDebt(
                                                formatRupiah(
                                                  _balance.debtRupiah,
                                                ),
                                              ),
                                              style: theme.textTheme.bodyMedium,
                                            ),
                                          if (_balance.depositRupiah > 0)
                                            Text(
                                              l10n.memberDetailBalanceDeposit(
                                                formatRupiah(
                                                  _balance.depositRupiah,
                                                ),
                                              ),
                                              style: theme.textTheme.bodyMedium,
                                            ),
                                          if (_balance.unpaidHarvestRupiah > 0)
                                            Text(
                                              l10n.memberDetailBalanceUnpaid(
                                                _balance.unpaidReceiptCount,
                                                formatRupiah(
                                                  _balance.unpaidHarvestRupiah,
                                                ),
                                              ),
                                              style: theme.textTheme.bodyMedium,
                                            ),
                                        ],
                                        const SizedBox(height: 12),
                                        OutlinedButton.icon(
                                          key: const Key(
                                            'member_open_debt_button',
                                          ),
                                          onPressed: _saving
                                              ? null
                                              : () async {
                                                  await context.push(
                                                    memberDebtRoute,
                                                    extra: MemberDebtArgs(
                                                      businessId:
                                                          widget.businessId,
                                                      memberId: member.id,
                                                    ),
                                                  );
                                                  if (mounted) {
                                                    await _load();
                                                  }
                                                },
                                          icon: const Icon(
                                            Icons.account_balance_wallet_outlined,
                                          ),
                                          label: Text(
                                            l10n.debtOpenHistoryButton,
                                          ),
                                        ),
                                        if (_balance.unpaidReceiptCount >
                                            0) ...[
                                          const SizedBox(height: 12),
                                          OutlinedButton.icon(
                                            key: const Key(
                                              'member_multi_pay_button',
                                            ),
                                            onPressed: _saving
                                                ? null
                                                : () async {
                                                    await context.push(
                                                      multiPayRoute,
                                                      extra: MemberDebtArgs(
                                                        businessId:
                                                            widget.businessId,
                                                        memberId: member.id,
                                                      ),
                                                    );
                                                    if (mounted) {
                                                      await _load();
                                                    }
                                                  },
                                            icon: const Icon(
                                              Icons.payments_outlined,
                                            ),
                                            label: Text(
                                              l10n.paymentMultiScreenTitle,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  l10n.memberDetailEditTitle,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  key: const Key('detail_member_name_field'),
                                  controller: _nameController,
                                  textCapitalization: TextCapitalization.words,
                                  onChanged: (value) {
                                    setState(() {});
                                    _checkDuplicateName(value);
                                  },
                                  decoration: InputDecoration(
                                    labelText: l10n.addMemberNameLabel,
                                    filled: true,
                                    fillColor: AppTheme.surfaceColor,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                                if (_duplicateMatches.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    key: const Key(
                                      'detail_duplicate_name_warning',
                                    ),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppTheme.warningBackgroundColor,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      l10n.addMemberDuplicateWarning,
                                      style: const TextStyle(
                                        color: AppTheme.warningTextColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                TextField(
                                  key: const Key(
                                    'detail_member_nickname_field',
                                  ),
                                  controller: _nicknameController,
                                  textCapitalization: TextCapitalization.words,
                                  onChanged: (_) => setState(() {}),
                                  decoration: InputDecoration(
                                    labelText: l10n.addMemberNicknameLabel,
                                    hintText: l10n.addMemberNicknameHint,
                                    filled: true,
                                    fillColor: AppTheme.surfaceColor,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextField(
                                  key: const Key(
                                    'detail_member_whatsapp_field',
                                  ),
                                  controller: _whatsappController,
                                  keyboardType: TextInputType.phone,
                                  onChanged: (_) => setState(() {}),
                                  decoration: InputDecoration(
                                    labelText: l10n.addMemberWhatsappLabel,
                                    hintText: l10n.addMemberWhatsappHint,
                                    helperText:
                                        l10n.memberDetailPhoneChangeHint,
                                    helperMaxLines: 2,
                                    filled: true,
                                    fillColor: AppTheme.surfaceColor,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                                if (member.isActive) ...[
                                  const SizedBox(height: 20),
                                  OutlinedButton.icon(
                                    key: const Key('deactivate_member_button'),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.errorColor,
                                      side: const BorderSide(
                                        color: AppTheme.errorColor,
                                        width: 1.5,
                                      ),
                                    ),
                                    onPressed: _saving
                                        ? null
                                        : _confirmDeactivateMember,
                                    icon: const Icon(
                                      Icons.person_off_outlined,
                                    ),
                                    label: Text(
                                      l10n.memberDetailDeactivateButton,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(AppTheme.screenPadding),
                          child: FilledButton(
                            key: const Key('detail_save_member_button'),
                            onPressed: validation.isValid && !_saving
                                ? _saveChanges
                                : null,
                            child: Text(l10n.memberDetailSaveButton),
                          ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}
