import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/members/ui/single_contact_picker.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Screen for adding a new member, either manually or via the zero-permission
/// single-contact system picker.
class AddMemberScreen extends ConsumerStatefulWidget {
  final String businessId;

  const AddMemberScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<AddMemberScreen> createState() => _AddMemberScreenState();
}

class _AddMemberScreenState extends ConsumerState<AddMemberScreen> {
  final _nameController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _whatsappController = TextEditingController();

  List<Member> _duplicateMatches = const [];
  bool _saving = false;
  bool _pickingContact = false;

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _whatsappController.dispose();
    super.dispose();
  }

  Future<void> _checkDuplicateName(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (_duplicateMatches.isNotEmpty) {
        setState(() => _duplicateMatches = const []);
      }
      return;
    }

    final repo = ref.read(memberRepositoryProvider);
    final check = await repo.findDuplicateNames(
      businessId: widget.businessId,
      name: trimmed,
    );
    if (!mounted) return;
    if (_nameController.text.trim() != trimmed) return;
    setState(() => _duplicateMatches = check.matchingMembers);
  }

  Future<void> _pickSingleContact() async {
    if (_pickingContact) return;
    setState(() => _pickingContact = true);
    try {
      final picker = ref.read(singleContactPickerProvider);
      final contact = await picker.pickSingleContact();
      if (!mounted || contact == null) return;

      if (contact.name.isNotEmpty) {
        _nameController.text = contact.name;
      }
      if (contact.phoneNumber != null && contact.phoneNumber!.isNotEmpty) {
        _whatsappController.text = contact.phoneNumber!;
      }
      setState(() {});
      await _checkDuplicateName(_nameController.text);
    } finally {
      if (mounted) setState(() => _pickingContact = false);
    }
  }

  Future<void> _save() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _saving) return;

    final validation = validateMemberInput(
      name: _nameController.text,
      nickname: _nicknameController.text,
      hasDuplicateName: _duplicateMatches.isNotEmpty,
    );
    if (!validation.isValid) return;

    setState(() => _saving = true);
    try {
      await ref.read(memberRepositoryProvider).createMember(
        businessId: widget.businessId,
        name: _nameController.text,
        nickname: _nicknameController.text,
        whatsappNumber: _whatsappController.text,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      context.pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final validation = validateMemberInput(
      name: _nameController.text,
      nickname: _nicknameController.text,
      hasDuplicateName: _duplicateMatches.isNotEmpty,
    );

    return Scaffold(
      key: const Key('add_member_screen'),
      appBar: AppBar(title: Text(l10n.addMemberTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('pick_single_contact_button'),
                      onPressed: _pickingContact ? null : _pickSingleContact,
                      icon: const Icon(Icons.contact_phone_outlined),
                      label: Text(l10n.addMemberPickContactButton),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.addMemberPickContactHint,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      key: const Key('add_member_name_field'),
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (value) {
                        setState(() {});
                        _checkDuplicateName(value);
                      },
                      decoration: InputDecoration(
                        labelText: l10n.addMemberNameLabel,
                        hintText: l10n.addMemberNameHint,
                        errorText: _nameController.text.isEmpty
                            ? null
                            : (validation.nameError != null
                                ? l10n.addMemberNameRequired
                                : null),
                        filled: true,
                        fillColor: AppTheme.surfaceColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    if (_duplicateMatches.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        key: const Key('duplicate_name_warning'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.warningBackgroundColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.addMemberDuplicateWarning,
                              style: const TextStyle(
                                color: AppTheme.warningTextColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 6),
                            for (final match in _duplicateMatches)
                              Text(
                                match.disambiguationParts.isNotEmpty
                                    ? '• ${match.name} (${match.disambiguationParts.join(' • ')})'
                                    : '• ${match.name}',
                                style: const TextStyle(
                                  color: AppTheme.warningTextColor,
                                  fontSize: 14,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('add_member_nickname_field'),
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
                      key: const Key('add_member_whatsapp_field'),
                      controller: _whatsappController,
                      keyboardType: TextInputType.phone,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.addMemberWhatsappLabel,
                        hintText: l10n.addMemberWhatsappHint,
                        filled: true,
                        fillColor: AppTheme.surfaceColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: FilledButton(
                key: const Key('save_member_button'),
                onPressed: validation.isValid && !_saving ? _save : null,
                child: Text(l10n.addMemberSaveButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
