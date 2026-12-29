import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/staff/domain/staff_security.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shared-device per-user PIN screen (`UC-26-T3`).
///
/// Allows multiple operators sharing one weighing phone to set and verify
/// their own 4-6 digit PIN offline.
class StaffPinScreen extends ConsumerStatefulWidget {
  final String businessId;
  final void Function(String accountId, String displayName)? onVerified;

  const StaffPinScreen({
    super.key,
    required this.businessId,
    this.onVerified,
  });

  @override
  ConsumerState<StaffPinScreen> createState() => _StaffPinScreenState();
}

class _StaffPinScreenState extends ConsumerState<StaffPinScreen> {
  final _pinController = TextEditingController();
  List<StoredUserPin> _storedPins = const [];
  String? _selectedAccountId;
  String? _errorText;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final store = ref.read(devicePinStoreProvider);
    final pins = await store.listAll();
    if (!mounted) return;
    setState(() {
      _storedPins = pins;
      _selectedAccountId ??= pins.isNotEmpty ? pins.first.accountId : null;
      _loading = false;
    });
  }

  Future<void> _saveCurrentUserPin() async {
    final l10n = AppLocalizations.of(context)!;
    final pin = _pinController.text.trim();
    if (!validatePinFormat(pin).isValid) {
      setState(() => _errorText = l10n.staffPinInvalidFormat);
      return;
    }

    final session = ref.read(sessionControllerProvider);
    final accountId = session?.accountId ?? 'local-user';
    final displayName = session?.name ?? accountId;
    final nowIso = ref.read(clockProvider).nowIsoUtc();

    final record = PinHashHelper.createRecord(
      accountId: accountId,
      displayName: displayName,
      pin: pin,
      updatedAtIso: nowIso,
    );

    await ref.read(devicePinStoreProvider).save(record);
    _pinController.clear();
    if (!mounted) return;
    setState(() => _errorText = null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.staffPinSavedMessage)),
    );
    await _load();
  }

  Future<void> _verifySelectedPin() async {
    final l10n = AppLocalizations.of(context)!;
    final selectedId = _selectedAccountId;
    if (selectedId == null) return;

    final record = await ref.read(devicePinStoreProvider).getForAccount(selectedId);
    if (record == null) return;

    final candidate = _pinController.text.trim();
    if (!PinHashHelper.verify(record, candidate)) {
      if (!mounted) return;
      setState(() => _errorText = l10n.staffPinWrongError);
      return;
    }

    _pinController.clear();
    if (!mounted) return;
    setState(() => _errorText = null);
    widget.onVerified?.call(record.accountId, record.displayName);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.staffPinVerifiedMessage(record.displayName))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('staff_pin_screen'),
      appBar: AppBar(title: Text(l10n.staffPinScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Text(l10n.staffPinSubtitle, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  if (_storedPins.isNotEmpty) ...[
                    for (final entry in _storedPins) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        color: _selectedAccountId == entry.accountId
                            ? AppTheme.lightGreenSurfaceColor
                            : AppTheme.surfaceColor,
                        child: ListTile(
                          key: Key('staff_pin_user_${entry.accountId}'),
                          leading: Icon(
                            _selectedAccountId == entry.accountId
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: AppTheme.primaryColor,
                          ),
                          title: Text(entry.displayName),
                          onTap: () => setState(
                            () => _selectedAccountId = entry.accountId,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],
                  ],
                  TextField(
                    key: const Key('staff_pin_input'),
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    decoration: InputDecoration(
                      labelText: l10n.staffPinFieldLabel,
                      errorText: _errorText,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_selectedAccountId != null) ...[
                    FilledButton(
                      key: const Key('staff_pin_verify_button'),
                      onPressed: _verifySelectedPin,
                      child: Text(l10n.staffPinVerifyButton),
                    ),
                    const SizedBox(height: 10),
                  ],
                  OutlinedButton(
                    key: const Key('staff_pin_set_button'),
                    onPressed: _saveCurrentUserPin,
                    child: Text(l10n.staffPinSetButton),
                  ),
                ],
              ),
      ),
    );
  }
}
