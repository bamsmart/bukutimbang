import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/debts/data/debt_repository.dart';
import 'package:bukutimbang/features/debts/domain/debt_models.dart';
import 'package:bukutimbang/features/debts/ui/debt_history_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Form screen to record a new debt or historical opening balance (`saldo awal`)
/// with optional due date and agreement photo (`UC-10-T2`, `T4`, `T6`).
class AddDebtScreen extends ConsumerStatefulWidget {
  final String businessId;
  final String memberId;

  const AddDebtScreen({
    super.key,
    required this.businessId,
    required this.memberId,
  });

  @override
  ConsumerState<AddDebtScreen> createState() => _AddDebtScreenState();
}

class _AddDebtScreenState extends ConsumerState<AddDebtScreen> {
  final _amountController = TextEditingController();
  final _dueDateController = TextEditingController();
  final _noteController = TextEditingController();

  bool _isOpeningBalance = false;
  String? _photoLocalPath;
  AgreementPhotoSource _photoSource = AgreementPhotoSource.camera;
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _dueDateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  int? _parseRupiah(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }

  Future<void> _pickPhoto() async {
    final picker = ref.read(agreementPhotoPickerProvider);
    if (picker != null) {
      final picked = await picker.pickAgreementPhoto();
      if (picked != null && mounted) {
        setState(() {
          _photoLocalPath = picked.path;
          _photoSource = picked.source;
        });
      }
      return;
    }
    final path = await ref.read(photoCaptureServiceProvider).captureAndQueue(
      table: 'foto_kesepakatan',
      rowId: widget.memberId,
      fromCamera: true,
    );
    if (path != null && mounted) {
      setState(() {
        _photoLocalPath = path;
        _photoSource = AgreementPhotoSource.camera;
      });
    }
  }

  Future<void> _save() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _saving) return;

    final l10n = AppLocalizations.of(context)!;
    final amount = _parseRupiah(_amountController.text);
    if (amount == null || amount <= 0) {
      setState(() => _errorText = l10n.debtAmountInvalidError);
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      await ref.read(debtRepositoryProvider).recordNewDebt(
        businessId: widget.businessId,
        memberId: widget.memberId,
        amountRupiah: amount,
        dueDateYmd: _dueDateController.text.trim().isEmpty
            ? null
            : _dueDateController.text.trim(),
        note: _noteController.text,
        isOpeningBalance: _isOpeningBalance,
        localPhotoPath: _photoLocalPath,
        photoSource: _photoSource,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.debtSavedMessage)),
      );
      await Navigator.of(context).maybePop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      key: const Key('add_debt_screen'),
      appBar: AppBar(title: Text(l10n.debtAddScreenTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      key: const Key('debt_opening_balance_switch'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.debtOpeningBalanceToggle),
                      value: _isOpeningBalance,
                      onChanged: (v) => setState(() => _isOpeningBalance = v),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('debt_amount_field'),
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() => _errorText = null),
                      decoration: InputDecoration(
                        labelText: l10n.debtAmountLabel,
                        errorText: _errorText,
                        filled: true,
                        fillColor: AppTheme.surfaceColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('debt_due_date_field'),
                      controller: _dueDateController,
                      decoration: InputDecoration(
                        labelText: l10n.debtDueDateFieldLabel,
                        filled: true,
                        fillColor: AppTheme.surfaceColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('debt_note_field'),
                      controller: _noteController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: l10n.debtNoteFieldLabel,
                        filled: true,
                        fillColor: AppTheme.surfaceColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      key: const Key('debt_attach_photo_button'),
                      onPressed: _saving ? null : _pickPhoto,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(
                        _photoLocalPath != null
                            ? l10n.debtPhotoAttachedLabel
                            : l10n.debtAttachPhotoButton,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: FilledButton(
                key: const Key('debt_save_new_button'),
                onPressed: _saving ? null : _save,
                child: Text(l10n.debtSaveNewButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
