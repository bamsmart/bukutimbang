import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum OwnerKasbonKind { newLoan, openingBalance, paper }

class OwnerKasbonEntry {
  final OwnerKasbonKind kind;
  final int amountRupiah;
  final String purpose;
  final int? installmentRupiah;
  final String? photoPath;

  const OwnerKasbonEntry({
    required this.kind,
    required this.amountRupiah,
    required this.purpose,
    this.installmentRupiah,
    this.photoPath,
  });
}

/// The owner records money already lent (`UC-33`): new money, a loan from
/// before the app, or a signed paper receipt for a worker without an account.
class OwnerKasbonDialog extends StatefulWidget {
  final bool workerHasAccount;

  /// A new loan is only possible while the tenancy is active.
  final bool tenancyIsActive;
  final Future<String?> Function() onTakePhoto;

  const OwnerKasbonDialog({
    super.key,
    required this.workerHasAccount,
    required this.tenancyIsActive,
    required this.onTakePhoto,
  });

  @override
  State<OwnerKasbonDialog> createState() => _OwnerKasbonDialogState();
}

class _OwnerKasbonDialogState extends State<OwnerKasbonDialog> {
  late OwnerKasbonKind _kind = !widget.workerHasAccount
      ? OwnerKasbonKind.paper
      : widget.tenancyIsActive
      ? OwnerKasbonKind.newLoan
      : OwnerKasbonKind.openingBalance;
  final _amount = TextEditingController();
  final _purpose = TextEditingController();
  final _installment = TextEditingController();
  String? _photoPath;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _purpose.dispose();
    _installment.dispose();
    super.dispose();
  }

  static int? _rupiah(TextEditingController c) =>
      int.tryParse(c.text.replaceAll(RegExp(r'[^0-9]'), ''));

  Future<void> _takePhoto() async {
    final path = await widget.onTakePhoto();
    if (path == null || !mounted) return;
    setState(() {
      _photoPath = path;
      _error = null;
    });
  }

  void _save() {
    final l10n = AppLocalizations.of(context)!;
    final amount = _rupiah(_amount) ?? 0;
    final purpose = _purpose.text.trim();
    final error = amount <= 0
        ? l10n.kasbonOwnerAmountMissing
        : purpose.isEmpty && _kind != OwnerKasbonKind.openingBalance
        ? l10n.kasbonOwnerPurposeMissing
        : _photoPath == null && _kind != OwnerKasbonKind.newLoan
        ? l10n.kasbonOwnerPhotoMissing
        : null;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final installment = _rupiah(_installment);
    Navigator.of(context).pop(
      OwnerKasbonEntry(
        kind: _kind,
        amountRupiah: amount,
        purpose: purpose,
        installmentRupiah: installment == 0 ? null : installment,
        photoPath: _photoPath,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.kasbonOwnerRecordButton),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.workerHasAccount && widget.tenancyIsActive)
              RadioGroup<OwnerKasbonKind>(
                groupValue: _kind,
                onChanged: (v) {
                  if (v != null) setState(() => _kind = v);
                },
                child: Column(
                  children: [
                    RadioListTile(
                      key: const Key('owner_kasbon_kind_new'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.kasbonOwnerKindNew),
                      value: OwnerKasbonKind.newLoan,
                    ),
                    RadioListTile(
                      key: const Key('owner_kasbon_kind_opening'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.kasbonOwnerKindOpening),
                      value: OwnerKasbonKind.openingBalance,
                    ),
                  ],
                ),
              ),
            Text(
              widget.workerHasAccount
                  ? l10n.kasbonOwnerWaitNote
                  : l10n.kasbonOwnerPaperNote,
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('owner_kasbon_amount_field'),
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.kasbonAmountLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('owner_kasbon_purpose_field'),
              controller: _purpose,
              decoration: InputDecoration(labelText: l10n.kasbonPurposeLabel),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('owner_kasbon_installment_field'),
              controller: _installment,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: l10n.kasbonOwnerInstallmentLabel,
              ),
            ),
            const SizedBox(height: 12),
            if (_kind != OwnerKasbonKind.newLoan) ...[
              Text(
                l10n.kasbonKtpReminder,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              OutlinedButton.icon(
                key: const Key('owner_kasbon_photo_button'),
                onPressed: _takePhoto,
                icon: Icon(
                  _photoPath == null ? Icons.camera_alt_outlined : Icons.check,
                ),
                label: Text(
                  _photoPath != null
                      ? l10n.photoAttachedLabel
                      : _kind == OwnerKasbonKind.paper
                      ? l10n.kasbonOwnerPaperPhotoLabel
                      : l10n.kasbonOwnerOldNotePhotoLabel,
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const Key('owner_kasbon_error_text'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          key: const Key('owner_kasbon_save_button'),
          onPressed: _save,
          child: Text(l10n.pointsDialogSaveButton),
        ),
      ],
    );
  }
}
