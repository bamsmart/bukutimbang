import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Screen to create a collector's business, first weighing location, and
/// default quality grade in a single transaction (`UC-04-T2`).
class CreateBusinessScreen extends ConsumerStatefulWidget {
  const CreateBusinessScreen({super.key});

  @override
  ConsumerState<CreateBusinessScreen> createState() =>
      _CreateBusinessScreenState();
}

class _CreateBusinessScreenState extends ConsumerState<CreateBusinessScreen> {
  final _businessNameController = TextEditingController();
  final _locationController = TextEditingController();
  final _qualityController = TextEditingController();
  final Commodity _commodity = Commodity.rubber;
  bool _nameTouched = false;
  bool _locationTouched = false;
  bool _saving = false;
  bool _defaultsInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_defaultsInitialized) {
      _defaultsInitialized = true;
      if (_qualityController.text.isEmpty) {
        _qualityController.text =
            AppLocalizations.of(context)!.defaultLocationName;
      }
    }
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _locationController.dispose();
    _qualityController.dispose();
    super.dispose();
  }

  BusinessSetupValidation get _validation => validateBusinessSetup(
    businessName: _businessNameController.text,
    commodity: _commodity,
    firstLocationName: _locationController.text,
    defaultQualityName: _qualityController.text,
  );

  Future<void> _handleSave() async {
    setState(() {
      _nameTouched = true;
      _locationTouched = true;
    });
    if (!_validation.isValid || _saving) return;

    final session = ref.read(sessionControllerProvider);
    if (session == null) return;

    setState(() => _saving = true);
    try {
      await ref
          .read(businessRepositoryProvider)
          .createBusinessWithDefaults(
            ownerAccountId: session.accountId,
            deviceCode: session.deviceCode,
            businessName: _businessNameController.text,
            commodity: _commodity,
            firstLocationName: _locationController.text,
            defaultQualityName: _qualityController.text,
          );

      ref.invalidate(collectorHomeDataProvider);
      if (mounted) {
        context.go(collectorHomeRoute);
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final validation = _validation;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.createBusinessTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.createBusinessQuestion,
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('business_name_field'),
                        controller: _businessNameController,
                        decoration: InputDecoration(
                          labelText: l10n.createBusinessNameLabel,
                          hintText: l10n.createBusinessNameHint,
                          errorText: _nameTouched &&
                                  validation.businessNameError != null
                              ? l10n.createBusinessNameRequired
                              : null,
                        ),
                        onChanged: (_) => setState(() => _nameTouched = true),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.createBusinessCommodityLabel,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            key: const Key('commodity_rubber_chip'),
                            label: Text(l10n.commodityRubber),
                            selected: _commodity == Commodity.rubber,
                            onSelected: (_) {},
                          ),
                          ChoiceChip(
                            key: const Key('commodity_palm_oil_chip'),
                            label: Text(l10n.commodityPalmOilComingSoon),
                            selected: false,
                            onSelected: null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('first_location_field'),
                        controller: _locationController,
                        decoration: InputDecoration(
                          labelText: l10n.createBusinessLocationLabel,
                          hintText: l10n.createBusinessLocationHint,
                          errorText: _locationTouched &&
                                  validation.locationNameError != null
                              ? l10n.createBusinessLocationRequired
                              : null,
                        ),
                        onChanged: (_) =>
                            setState(() => _locationTouched = true),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        key: const Key('default_quality_field'),
                        controller: _qualityController,
                        decoration: InputDecoration(
                          labelText: l10n.createBusinessQualityLabel,
                          errorText: validation.qualityNameError != null
                              ? l10n.createBusinessQualityRequired
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('save_business_button'),
                onPressed: validation.isValid && !_saving ? _handleSave : null,
                child: Text(l10n.createBusinessSaveButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
