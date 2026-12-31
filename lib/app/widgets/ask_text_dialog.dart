import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Asks for one line of text. Returns null when cancelled, never an empty text:
/// pressing the button too early says what is missing instead of closing.
Future<String?> askForText(
  BuildContext context, {
  required String title,
  required String label,
  required String missing,
  required String button,
  Key? fieldKey,
  bool digitsOnly = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _AskTextDialog(
    title: title,
    label: label,
    missing: missing,
    button: button,
    fieldKey: fieldKey,
    digitsOnly: digitsOnly,
  ),
);

class _AskTextDialog extends StatefulWidget {
  const _AskTextDialog({
    required this.title,
    required this.label,
    required this.missing,
    required this.button,
    required this.fieldKey,
    required this.digitsOnly,
  });

  final String title;
  final String label;
  final String missing;
  final String button;
  final Key? fieldKey;
  final bool digitsOnly;

  @override
  State<_AskTextDialog> createState() => _AskTextDialogState();
}

class _AskTextDialogState extends State<_AskTextDialog> {
  final _ctrl = TextEditingController();
  bool _missing = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      setState(() => _missing = true);
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: TextField(
      key: widget.fieldKey,
      controller: _ctrl,
      autofocus: true,
      maxLines: widget.digitsOnly ? 1 : null,
      keyboardType: widget.digitsOnly ? TextInputType.number : null,
      inputFormatters: [
        if (widget.digitsOnly) FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration(
        labelText: widget.label,
        errorText: _missing ? widget.missing : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(AppLocalizations.of(context)!.actionCancel),
      ),
      FilledButton(
        key: const Key('ask_text_submit'),
        onPressed: _submit,
        child: Text(widget.button),
      ),
    ],
  );
}
