import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Screen for business owner to invite, inspect, and revoke weighing staff
/// (`UC-26-T2`), plus navigate to PIN, correction report, and scale calibration.
class StaffListScreen extends ConsumerStatefulWidget {
  final String businessId;

  const StaffListScreen({super.key, required this.businessId});

  @override
  ConsumerState<StaffListScreen> createState() => _StaffListScreenState();
}

class _StaffListScreenState extends ConsumerState<StaffListScreen> {
  List<StaffMember> _activeStaff = const [];
  List<PendingStaffInvite> _pendingInvites = const [];
  String _businessName = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(staffRepositoryProvider);
    final active = await repo.listActiveStaff(widget.businessId);
    final pending = await repo.listPendingInvitations(widget.businessId);

    var businessName = '';
    try {
      final session = ref.read(sessionControllerProvider);
      if (session != null) {
        final biz = await ref
            .read(businessRepositoryProvider)
            .getPrimaryBusiness(session.accountId);
        businessName = biz?.name ?? '';
      }
    } catch (_) {
      businessName = '';
    }

    if (!mounted) return;
    setState(() {
      _activeStaff = active;
      _pendingInvites = pending;
      _businessName = businessName;
      _loading = false;
    });
  }

  Future<void> _showInviteDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final nameController = TextEditingController();
    final waController = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.staffInviteDialogTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('staff_invite_name_field'),
              controller: nameController,
              decoration: InputDecoration(labelText: l10n.staffNameLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('staff_invite_wa_field'),
              controller: waController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: l10n.staffWaLabel),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('staff_invite_confirm_button'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.staffInviteButton),
          ),
        ],
      ),
    );

    final name = nameController.text.trim();
    final wa = waController.text.trim();
    nameController.dispose();
    waController.dispose();

    if (submitted != true || name.isEmpty || !mounted) return;

    final session = ref.read(sessionControllerProvider);
    final actorId = session?.accountId ?? 'owner';
    final deviceCode = session?.deviceCode ?? 'LOCL';

    final created = await ref.read(staffRepositoryProvider).createStaffInvitation(
          businessId: widget.businessId,
          inviteeName: name,
          whatsappNumber: wa,
          actorAccountId: actorId,
          deviceCode: deviceCode,
        );

    final message = l10n.staffInviteWaMessage(
      name,
      _businessName.isEmpty ? l10n.appName : _businessName,
      created.inviteUrl.toString(),
    );

    await ref.read(whatsappLauncherProvider).openInvite(
          whatsappNumber: wa.isEmpty ? null : wa,
          message: message,
        );

    await _load();
  }

  Future<void> _confirmRevoke(StaffMember staff) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.staffRevokeConfirmTitle),
        content: Text(l10n.staffRevokeConfirmBody(staff.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: Key('staff_revoke_confirm_${staff.accountId}'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.errorColor,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.staffRevokeButton),
          ),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    final session = ref.read(sessionControllerProvider);
    await ref.read(staffRepositoryProvider).revokeStaff(
          businessId: widget.businessId,
          staffAccountId: staff.accountId,
          actorAccountId: session?.accountId ?? 'owner',
          deviceCode: session?.deviceCode ?? 'LOCL',
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.staffRevokedMessage)),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('staff_list_screen'),
      appBar: AppBar(title: Text(l10n.staffScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('open_staff_corrections_button'),
                          icon: const Icon(Icons.fact_check_outlined),
                          label: Text(l10n.staffCorrectionReportTitle),
                          onPressed: () => context.push(
                            staffCorrectionReportRoute,
                            extra: widget.businessId,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          key: const Key('open_scale_calibration_button'),
                          icon: const Icon(Icons.scale_outlined),
                          label: Text(l10n.staffCalibrationScreenTitle),
                          onPressed: () => context.push(
                            scaleCalibrationRoute,
                            extra: widget.businessId,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('open_staff_pin_button'),
                    icon: const Icon(Icons.pin_outlined),
                    label: Text(l10n.staffPinScreenTitle),
                    onPressed: () => context.push(
                      staffPinRoute,
                      extra: widget.businessId,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.staffActiveSectionTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (_activeStaff.isEmpty)
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          l10n.staffEmptyActive,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    for (final staff in _activeStaff) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          title: Text(staff.name),
                          subtitle: staff.whatsappNumber != null
                              ? Text(staff.whatsappNumber!)
                              : null,
                          trailing: TextButton(
                            key: Key('staff_revoke_${staff.accountId}'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.errorColor,
                            ),
                            onPressed: () => _confirmRevoke(staff),
                            child: Text(l10n.staffRevokeButton),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],
                  if (_pendingInvites.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      l10n.staffPendingSectionTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final invite in _pendingInvites) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          title: Text(invite.inviteeName),
                          subtitle: invite.whatsappNumber != null
                              ? Text(invite.whatsappNumber!)
                              : null,
                          leading: const Icon(Icons.hourglass_bottom),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    key: const Key('staff_invite_button'),
                    icon: const Icon(Icons.person_add_outlined),
                    label: Text(l10n.staffInviteButton),
                    onPressed: _showInviteDialog,
                  ),
                ],
              ),
      ),
    );
  }
}
