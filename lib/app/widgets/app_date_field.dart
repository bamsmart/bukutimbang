import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Date input that is picked from a calendar, never typed.
///
/// [controller] keeps holding `YYYY-MM-DD` for the repositories, while the
/// screen shows `10 Januari 2027`.
class AppDateField extends ConsumerWidget {
  const AppDateField({
    super.key,
    required this.controller,
    required this.label,
    this.helperText,
    this.enabled = true,
    this.canClear = false,
    this.lastDate,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? helperText;
  final bool enabled;

  /// Shows a clear button. Use it only when the date may stay empty.
  final bool canClear;

  /// Latest date that can be picked, for example today for past events.
  final DateTime? lastDate;
  final VoidCallback? onChanged;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    // Unfocus the field itself, not its scope: the scope would give the field
    // its focus back after the calendar closes, and the keyboard would cover
    // the save button.
    FocusManager.instance.primaryFocus?.unfocus();
    final l10n = AppLocalizations.of(context)!;
    final now = ref.read(clockProvider).nowUtc().toLocal();
    final current = DateTime.tryParse(controller.text.trim());
    final wanted = current ?? DateTime(now.year, now.month, now.day);
    final initial = lastDate != null && wanted.isAfter(lastDate!)
        ? lastDate!
        : wanted;
    final firstYear = initial.year < now.year - 5 ? initial.year : now.year - 5;
    final lastYear = initial.year > now.year + 5 ? initial.year : now.year + 5;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(firstYear),
      lastDate: lastDate ?? DateTime(lastYear, 12, 31),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: label,
      confirmText: l10n.datePickerUseButton,
      cancelText: l10n.actionCancel,
    );
    if (picked == null || !context.mounted) return;
    controller.text =
        '${picked.year.toString().padLeft(4, '0')}-'
        '${picked.month.toString().padLeft(2, '0')}-'
        '${picked.day.toString().padLeft(2, '0')}';
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final hasDate = value.text.trim().isNotEmpty;
        return Semantics(
          button: true,
          enabled: enabled,
          child: InkWell(
            onTap: enabled ? () => _pick(context, ref) : null,
            borderRadius: BorderRadius.circular(AppTheme.buttonRadius),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                helperText: helperText,
                helperMaxLines: 3,
                enabled: enabled,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                suffixIcon: canClear && hasDate && enabled
                    ? IconButton(
                        tooltip: l10n.datePickerClearTooltip,
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          controller.clear();
                          onChanged?.call();
                        },
                      )
                    : const Icon(Icons.calendar_today_outlined),
              ),
              child: Text(
                hasDate
                    ? formatDateForPeople(value.text)
                    : l10n.datePickerEmptyHint,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: hasDate && enabled
                      ? AppTheme.textColor
                      : AppTheme.secondaryTextColor,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
