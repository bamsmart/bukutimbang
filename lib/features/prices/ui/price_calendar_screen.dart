import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/prices/data/price_repository.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Loaded state for [PriceCalendarScreen].
class PriceCalendarData {
  final List<WeighingLocation> locations;
  final List<QualityGrade> qualities;
  final List<PricePlan> plans;

  const PriceCalendarData({
    required this.locations,
    required this.qualities,
    required this.plans,
  });
}

final priceCalendarDataProvider =
    FutureProvider.family<PriceCalendarData, String>((ref, businessId) async {
      final businessRepo = ref.watch(businessRepositoryProvider);
      final priceRepo = ref.watch(priceRepositoryProvider);

      final locations = (await businessRepo.listLocations(businessId))
          .where((l) => l.isActive)
          .toList(growable: false);
      final qualities = (await businessRepo.listQualities(businessId))
          .where((q) => q.isActive)
          .toList(growable: false);
      final plans = await priceRepo.listPricePlans(businessId: businessId);

      return PriceCalendarData(
        locations: locations,
        qualities: qualities,
        plans: plans,
      );
    });

/// Calendar and overview screen for collector price plans (`UC-06-T3`).
class PriceCalendarScreen extends ConsumerStatefulWidget {
  final String businessId;

  const PriceCalendarScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<PriceCalendarScreen> createState() =>
      _PriceCalendarScreenState();
}

class _PriceCalendarScreenState extends ConsumerState<PriceCalendarScreen> {
  String? _selectedLocationId;
  late DateTime _visibleMonth;
  late String _selectedDateYmd;

  @override
  void initState() {
    super.initState();
    final today = ref.read(clockProvider).localToday();
    _visibleMonth = DateTime.utc(today.year, today.month, 1);
    _selectedDateYmd = formatYmdDate(today);
  }

  void _shiftMonth(int deltaMonths) {
    setState(() {
      _visibleMonth = DateTime.utc(
        _visibleMonth.year,
        _visibleMonth.month + deltaMonths,
        1,
      );
    });
  }

  Future<void> _openPriceForm() async {
    final saved = await context.push<bool>(
      priceFormRoute,
      extra: widget.businessId,
    );
    if (saved == true) {
      ref.invalidate(priceCalendarDataProvider(widget.businessId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final today = ref.watch(clockProvider).localToday();
    final todayYmd = formatYmdDate(today);
    final dataAsync = ref.watch(priceCalendarDataProvider(widget.businessId));

    return Scaffold(
      key: const Key('price_calendar_screen'),
      appBar: AppBar(title: Text(l10n.pricesTitle)),
      body: SafeArea(
        child: dataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(error.toString()),
          ),
          data: (data) {
            final locationNames = <String, String>{
              for (final loc in data.locations) loc.id: loc.name,
            };
            final qualityNames = <String, String>{
              for (final q in data.qualities) q.id: q.name,
            };

            final monthStart = DateTime.utc(
              _visibleMonth.year,
              _visibleMonth.month,
              1,
            );
            final monthEnd = DateTime.utc(
              _visibleMonth.year,
              _visibleMonth.month + 1,
              0,
            );
            final monthStartYmd = formatYmdDate(monthStart);
            final monthEndYmd = formatYmdDate(monthEnd);
            final monthPlans = data.plans.where((plan) {
              if (_selectedLocationId != null &&
                  plan.locationId != null &&
                  plan.locationId != _selectedLocationId) {
                return false;
              }
              return priceRangesOverlap(
                startA: plan.validFrom,
                endA: plan.validUntil,
                startB: monthStartYmd,
                endB: monthEndYmd,
              );
            }).toList(growable: false);

            final daysInMonth = monthEnd.day;
            final firstWeekdayOffset = monthStart.weekday - 1; // Mon = 0
            final monthLabel = DateFormat(
              'MMMM yyyy',
              'id_ID',
            ).format(_visibleMonth);

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                        // ── Location filter chips ─────────────────────────
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              key: const Key('calendar_location_all'),
                              label: Text(l10n.pricesAllLocations),
                              selected: _selectedLocationId == null,
                              onSelected: (_) =>
                                  setState(() => _selectedLocationId = null),
                            ),
                            for (final loc in data.locations)
                              ChoiceChip(
                                key: Key('calendar_location_${loc.id}'),
                                label: Text(loc.name),
                                selected: _selectedLocationId == loc.id,
                                onSelected: (_) =>
                                    setState(() => _selectedLocationId = loc.id),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                        // ── Effective prices for selected date hero card ──
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.darkGreenColor,
                            borderRadius: BorderRadius.circular(
                              AppTheme.numberCardRadius,
                            ),
                          ),
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedDateYmd == todayYmd
                                    ? l10n.pricesTodayCardTitle
                                    : _selectedDateYmd,
                                style: const TextStyle(
                                  color: AppTheme.onDarkGreenMutedColor,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (final quality in data.qualities) ...[
                                Builder(
                                  builder: (_) {
                                    final resolved = findPrice(
                                      plans: data.plans,
                                      dateYmd: _selectedDateYmd,
                                      locationId: _selectedLocationId,
                                      qualityId: quality.id,
                                      businessId: widget.businessId,
                                    );
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              quality.name,
                                              style: const TextStyle(
                                                color: AppTheme.onPrimaryColor,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            resolved != null
                                                ? '${formatRupiah(resolved.pricePerKg)}${l10n.pricesPerKgUnit}'
                                                : l10n.pricesNotSetYet,
                                            key: Key(
                                              'effective_price_${quality.id}',
                                            ),
                                            style: const TextStyle(
                                              color: AppTheme.highlightAccentColor,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                        // ── Month calendar grid ───────────────────────────
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    IconButton(
                                      key: const Key('calendar_prev_month'),
                                      onPressed: () => _shiftMonth(-1),
                                      icon: const Icon(Icons.chevron_left),
                                    ),
                                    Flexible(
                                      child: Text(
                                        monthLabel,
                                        style: theme.textTheme.titleMedium,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    IconButton(
                                      key: const Key('calendar_next_month'),
                                      onPressed: () => _shiftMonth(1),
                                      icon: const Icon(Icons.chevron_right),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: firstWeekdayOffset + daysInMonth,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 7,
                                        mainAxisSpacing: 4,
                                        crossAxisSpacing: 4,
                                      ),
                                  itemBuilder: (context, index) {
                                    if (index < firstWeekdayOffset) {
                                      return const SizedBox.shrink();
                                    }
                                    final day = index - firstWeekdayOffset + 1;
                                    final dateYmd = formatYmdDate(
                                      DateTime.utc(
                                        _visibleMonth.year,
                                        _visibleMonth.month,
                                        day,
                                      ),
                                    );
                                    final isSelected =
                                        dateYmd == _selectedDateYmd;
                                    final hasPrice = data.qualities.any(
                                      (q) =>
                                          findPrice(
                                            plans: data.plans,
                                            dateYmd: dateYmd,
                                            locationId: _selectedLocationId,
                                            qualityId: q.id,
                                            businessId: widget.businessId,
                                          ) !=
                                          null,
                                    );

                                    return InkWell(
                                      key: Key('calendar_day_$dateYmd'),
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => setState(
                                        () => _selectedDateYmd = dateYmd,
                                      ),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppTheme.primaryColor
                                              : hasPrice
                                              ? AppTheme.lightGreenSurfaceColor
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          '$day',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: isSelected || hasPrice
                                                ? FontWeight.w700
                                                : FontWeight.w400,
                                            color: isSelected
                                                ? AppTheme.onPrimaryColor
                                                : AppTheme.textColor,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                        // ── Plan list for visible month ───────────────────
                        if (monthPlans.isEmpty)
                          Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                l10n.pricesCalendarEmpty,
                                style: theme.textTheme.bodyMedium,
                              ),
                            ),
                          )
                        else
                          for (final plan in monthPlans) ...[
                            Card(
                              margin: const EdgeInsets.only(
                                bottom: AppTheme.cardGap,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            qualityNames[plan.qualityId] ??
                                                plan.qualityId,
                                            style: theme.textTheme.titleMedium,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            plan.locationId == null
                                                ? l10n.pricesAllLocations
                                                : (locationNames[plan
                                                          .locationId] ??
                                                      plan.locationId!),
                                            style: theme.textTheme.bodyMedium,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            plan.validFrom == plan.validUntil
                                                ? plan.validFrom
                                                : l10n.pricesRangeLabel(
                                                    plan.validFrom,
                                                    plan.validUntil,
                                                  ),
                                            style: theme.textTheme.bodyMedium,
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '${formatRupiah(plan.pricePerKg)}${l10n.pricesPerKgUnit}',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                            color: AppTheme.primaryColor,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                      ],
                    ),
                  );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: FilledButton(
            key: const Key('prices_add_button'),
            onPressed: _openPriceForm,
            child: Text(l10n.pricesAddButton),
          ),
        ),
      ),
    );
  }
}
