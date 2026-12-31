import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/factory_sales/data/factory_sales_repository.dart';
import 'package:bukutimbang/features/factory_sales/domain/profit_calculator.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Form screen to record a factory sale from one or more weighing sessions
/// (supports partial session sales and business expenses, `UC-27-T3`).
class RecordFactorySaleScreen extends ConsumerStatefulWidget {
  final String businessId;

  const RecordFactorySaleScreen({super.key, required this.businessId});

  @override
  ConsumerState<RecordFactorySaleScreen> createState() =>
      _RecordFactorySaleScreenState();
}

class _RecordFactorySaleScreenState
    extends ConsumerState<RecordFactorySaleScreen> {
  final _factoryController = TextEditingController();
  final _dateController = TextEditingController();
  final _acceptedKgController = TextEditingController();
  final _priceController = TextEditingController();
  final _expenseTypeController = TextEditingController();
  final _expenseAmountController = TextEditingController();

  final Map<String, TextEditingController> _sessionKgControllers = {};
  List<SessionStockSummary> _stocks = const [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider).localToday();
    _dateController.text =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    _load();
  }

  @override
  void dispose() {
    _factoryController.dispose();
    _dateController.dispose();
    _acceptedKgController.dispose();
    _priceController.dispose();
    _expenseTypeController.dispose();
    _expenseAmountController.dispose();
    for (final c in _sessionKgControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final stocks = await ref
        .read(factorySalesRepositoryProvider)
        .listSessionStocks(widget.businessId);
    final available = stocks.where((s) => s.remainingGram > 0).toList();
    for (final s in available) {
      _sessionKgControllers.putIfAbsent(
        s.sessionId,
        () => TextEditingController(),
      );
    }
    if (!mounted) return;
    setState(() {
      _stocks = available;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final factory = _factoryController.text.trim();
    final acceptedGram = parseKgToGram(_acceptedKgController.text.trim());
    final sellPrice = int.tryParse(
      _priceController.text.replaceAll(RegExp(r'[^0-9]'), ''),
    );

    final picks = <SessionSalePick>[];
    for (final stock in _stocks) {
      final raw = _sessionKgControllers[stock.sessionId]?.text.trim() ?? '';
      if (raw.isEmpty) continue;
      final gram = parseKgToGram(raw);
      if (gram != null && gram > 0) {
        picks.add(SessionSalePick(sessionId: stock.sessionId, gramToSell: gram));
      }
    }

    if (factory.isEmpty ||
        acceptedGram == null ||
        acceptedGram <= 0 ||
        sellPrice == null ||
        sellPrice <= 0 ||
        picks.isEmpty) {
      return;
    }

    final expenseAmount = int.tryParse(
          _expenseAmountController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    final expenses = <NewBusinessExpenseInput>[
      if (expenseAmount > 0)
        NewBusinessExpenseInput(
          type: _expenseTypeController.text.trim().isEmpty
              ? 'angkut'
              : _expenseTypeController.text.trim(),
          amountRupiah: expenseAmount,
        ),
    ];

    setState(() => _saving = true);
    try {
      final session = ref.read(sessionControllerProvider);
      await ref.read(factorySalesRepositoryProvider).recordSale(
            businessId: widget.businessId,
            factoryName: factory,
            dateYmd: _dateController.text.trim(),
            factoryAcceptedGram: acceptedGram,
            salePricePerKg: sellPrice,
            sessionPicks: picks,
            expenses: expenses,
            actorAccountId: session?.accountId ?? 'owner',
            deviceCode: session?.deviceCode ?? 'LOCL',
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.factorySalesSavedMessage)),
      );
      if (context.canPop()) context.pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('record_factory_sale_screen'),
      appBar: AppBar(title: Text(l10n.factorySalesRecordTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  TextField(
                    key: const Key('factory_sale_name_field'),
                    controller: _factoryController,
                    decoration: InputDecoration(
                      labelText: l10n.factorySalesFactoryNameLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppDateField(
                    key: const Key('factory_sale_date_field'),
                    controller: _dateController,
                    label: l10n.factorySalesDateLabel,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('factory_sale_accepted_kg_field'),
                    controller: _acceptedKgController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l10n.factorySalesAcceptedKgLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('factory_sale_price_field'),
                    controller: _priceController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.factorySalesSellPriceLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.factorySalesSelectSessionsTitle,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  for (final stock in _stocks) ...[
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${formatDateForPeople(stock.dateYmd)} • ${l10n.factorySalesStockRemainingLabel(formatKg(stock.remainingGram))}',
                              style: theme.textTheme.bodyLarge,
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              key: Key('factory_sale_session_kg_${stock.sessionId}'),
                              controller: _sessionKgControllers[stock.sessionId],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: l10n.factorySalesSessionKgLabel,
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTheme.cardGap),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('factory_sale_expense_type_field'),
                    controller: _expenseTypeController,
                    decoration: InputDecoration(
                      labelText: l10n.factorySalesExpenseTypeLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('factory_sale_expense_amount_field'),
                    controller: _expenseAmountController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.factorySalesExpenseAmountLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    key: const Key('factory_sale_save_button'),
                    onPressed: _saving ? null : _save,
                    child: Text(l10n.factorySalesSaveButton),
                  ),
                ],
              ),
      ),
    );
  }
}
