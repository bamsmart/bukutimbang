import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Scale calibration (`tera timbangan`) screen (`UC-26-T4`).
///
/// The collector explicitly fills in the validity end date; the app never
/// invents or guesses calibration duration.
class ScaleCalibrationScreen extends ConsumerStatefulWidget {
  final String businessId;

  const ScaleCalibrationScreen({super.key, required this.businessId});

  @override
  ConsumerState<ScaleCalibrationScreen> createState() =>
      _ScaleCalibrationScreenState();
}

class _ScaleCalibrationScreenState
    extends ConsumerState<ScaleCalibrationScreen> {
  final _calibratedOnController = TextEditingController();
  final _validUntilController = TextEditingController();
  final _reminderDaysController = TextEditingController(text: '30');
  final _noteController = TextEditingController();

  ScaleCalibrationEvaluation _evaluation = const ScaleCalibrationEvaluation(
    status: ScaleCalibrationStatus.notConfigured,
  );
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _calibratedOnController.dispose();
    _validUntilController.dispose();
    _reminderDaysController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(staffRepositoryProvider);
    final calibration = await repo.loadScaleCalibration(widget.businessId);
    final evaluation = await repo.evaluateScaleCalibration(widget.businessId);

    if (!mounted) return;
    setState(() {
      _calibratedOnController.text = calibration?.calibratedOnYmd ?? '';
      _validUntilController.text = calibration?.validUntilYmd ?? '';
      _reminderDaysController.text =
          (calibration?.reminderDaysBefore ?? 30).toString();
      _noteController.text = calibration?.note ?? '';
      _evaluation = evaluation;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final validUntil = _validUntilController.text.trim();
    if (validUntil.isEmpty) return;

    final reminderDays = int.tryParse(_reminderDaysController.text.trim()) ?? 30;
    final session = ref.read(sessionControllerProvider);

    await ref.read(staffRepositoryProvider).saveScaleCalibration(
          businessId: widget.businessId,
          calibratedOnYmd: _calibratedOnController.text.trim(),
          validUntilYmd: validUntil,
          reminderDaysBefore: reminderDays < 0 ? 0 : reminderDays,
          note: _noteController.text.trim(),
          actorAccountId: session?.accountId ?? 'owner',
          deviceCode: session?.deviceCode ?? 'LOCL',
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.staffCalibrationSavedMessage)),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final (badgeBg, badgeFg, badgeText) = switch (_evaluation.status) {
      ScaleCalibrationStatus.notConfigured => (
        AppTheme.borderColor,
        AppTheme.secondaryTextColor,
        l10n.staffCalibrationStatusNotSet,
      ),
      ScaleCalibrationStatus.valid => (
        AppTheme.lightGreenSurfaceColor,
        AppTheme.primaryColor,
        l10n.staffCalibrationStatusValid(_evaluation.daysRemaining ?? 0),
      ),
      ScaleCalibrationStatus.expiringSoon => (
        AppTheme.warningBackgroundColor,
        AppTheme.warningTextColor,
        l10n.staffCalibrationStatusExpiringSoon(_evaluation.daysRemaining ?? 0),
      ),
      ScaleCalibrationStatus.expired => (
        AppTheme.errorBackgroundColor,
        AppTheme.errorColor,
        l10n.staffCalibrationStatusExpired(
          -(_evaluation.daysRemaining ?? 0),
        ),
      ),
    };

    return Scaffold(
      key: const Key('scale_calibration_screen'),
      appBar: AppBar(title: Text(l10n.staffCalibrationScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Container(
                    key: const Key('scale_calibration_status_badge'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      badgeText,
                      style: TextStyle(
                        color: badgeFg,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('scale_calibration_date_field'),
                    controller: _calibratedOnController,
                    decoration: InputDecoration(
                      labelText: l10n.staffCalibrationDateLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('scale_calibration_valid_until_field'),
                    controller: _validUntilController,
                    decoration: InputDecoration(
                      labelText: l10n.staffCalibrationValidUntilLabel,
                      helperText: l10n.staffCalibrationValidUntilHint,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('scale_calibration_reminder_days_field'),
                    controller: _reminderDaysController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.staffCalibrationReminderDaysLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('scale_calibration_note_field'),
                    controller: _noteController,
                    decoration: InputDecoration(
                      labelText: l10n.staffCalibrationNoteLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('scale_calibration_save_button'),
                    onPressed: _save,
                    child: Text(l10n.staffCalibrationSaveButton),
                  ),
                ],
              ),
      ),
    );
  }
}
