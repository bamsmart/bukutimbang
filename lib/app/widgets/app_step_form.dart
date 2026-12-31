import 'dart:typed_data';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One question per screen, with the main button always visible at the bottom
/// and what is missing written right above it.
class AppStepForm extends StatelessWidget {
  const AppStepForm({
    super.key,
    required this.title,
    required this.question,
    required this.children,
    required this.buttonKey,
    required this.buttonLabel,
    required this.onPressed,
    this.errorText,
    this.onBack,
  });

  final String title;
  final String question;
  final List<Widget> children;
  final Key buttonKey;
  final String buttonLabel;
  final VoidCallback? onPressed;
  final String? errorText;

  /// Goes to the previous step. Null leaves the screen as usual.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack?.call();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: ListView(
          key: ValueKey(question),
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          children: [
            Text(question, style: theme.textTheme.headlineMedium),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppTheme.screenPadding,
              8,
              AppTheme.screenPadding,
              AppTheme.screenPadding + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (errorText != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      errorText!,
                      key: const Key('form_error_text'),
                      style: const TextStyle(
                        color: AppTheme.errorColor,
                        fontSize: 16,
                      ),
                    ),
                  ),
                FilledButton(
                  key: buttonKey,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(
                      AppTheme.primaryButtonMinHeight,
                    ),
                  ),
                  onPressed: onPressed,
                  child: Text(buttonLabel, textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Camera-only evidence photo. Says "attached" only after a photo exists.
class AppPhotoField extends ConsumerWidget {
  const AppPhotoField({
    super.key,
    required this.buttonKey,
    required this.label,
    required this.photo,
    required this.onTaken,
  });

  final Key buttonKey;
  final String label;
  final TakenPhoto? photo;
  final ValueChanged<TakenPhoto> onTaken;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final Uint8List? bytes = photo?.bytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bytes != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            child: Image.memory(
              bytes,
              height: 180,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          key: buttonKey,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
          ),
          onPressed: () async {
            final taken = await pickPhotoOrExplain(
              context,
              () => ref.read(evidencePhotoPickerProvider).pick(
                fromCamera: true,
              ),
            );
            if (taken != null) onTaken(taken);
          },
          icon: Icon(bytes == null ? Icons.photo_camera : Icons.check_circle),
          label: Text(bytes == null ? label : l10n.photoTakenRetake),
        ),
      ],
    );
  }
}

/// Whole rupiah typed with or without separators, or null when empty.
int? parseTypedRupiah(String raw) =>
    int.tryParse(raw.replaceAll(RegExp(r'[^0-9]'), ''));

/// A quantity such as `2,5`, or null when it cannot be read.
double? parseTypedQuantity(String raw) {
  final v = double.tryParse(raw.trim().replaceAll(',', '.'));
  return v != null && v.isFinite && v >= 0 ? v : null;
}

String formatQuantity(double v) => v == v.roundToDouble()
    ? v.round().toString()
    : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '').replaceAll('.', ',');

/// Shows [message], used after something is saved. Rows wait on the phone until
/// there is a signal, so the message never claims that they were sent.
void showSavedMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
