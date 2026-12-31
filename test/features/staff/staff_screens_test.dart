import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/data/collector_home_repository.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/staff/data/staff_repository.dart';
import 'package:bukutimbang/features/staff/domain/staff_models.dart';
import 'package:bukutimbang/features/staff/domain/staff_reports.dart';
import 'package:bukutimbang/features/staff/domain/staff_security.dart';
import 'package:bukutimbang/features/staff/ui/scale_calibration_screen.dart';
import 'package:bukutimbang/features/staff/ui/staff_correction_report_screen.dart';
import 'package:bukutimbang/features/staff/ui/staff_pin_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/date_field.dart';

class _FixedClock implements Clock {
  final DateTime utc;
  const _FixedClock(this.utc);

  @override
  DateTime nowUtc() => utc;

  @override
  String nowIsoUtc() => utc.toIso8601String();
}

class _FakeStaffRepository implements StaffRepository {
  ScaleCalibration? calibration;
  final List<StaffCorrectionStats> stats;

  _FakeStaffRepository({this.stats = const []});

  @override
  Future<ScaleCalibration?> loadScaleCalibration(String businessId) async =>
      calibration;

  @override
  Future<ScaleCalibrationEvaluation> evaluateScaleCalibration(
    String businessId,
  ) async {
    return const ScaleCalibrationEvaluator().evaluate(
      calibration: calibration,
      todayYmd: '2026-12-29',
    );
  }

  @override
  Future<ScaleCalibration> saveScaleCalibration({
    required String businessId,
    required String? calibratedOnYmd,
    required String validUntilYmd,
    int reminderDaysBefore = 30,
    String? note,
    required String actorAccountId,
    required String deviceCode,
  }) async {
    calibration = ScaleCalibration(
      businessId: businessId,
      calibratedOnYmd: calibratedOnYmd,
      validUntilYmd: validUntilYmd,
      reminderDaysBefore: reminderDaysBefore,
      note: note,
    );
    return calibration!;
  }

  @override
  Future<List<StaffCorrectionStats>> loadCorrectionReport(
    String businessId,
  ) async => stats;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(Widget child, {List<dynamic> overrides = const []}) {
  return ProviderScope(
    overrides: overrides.cast(),
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('id'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets(
    'K2: staff home hides owner-only menus and blocks weighing after 8 days offline',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const CollectorHomeScreen(),
          overrides: [
            collectorHomeDataProvider.overrideWith(
              (ref) async => const CollectorHomeData(
                business: Business(
                  id: 'biz-1',
                  name: 'UD Karet Makmur',
                  commodity: Commodity.rubber,
                  ownerAccountId: 'owner-1',
                ),
                summary: CollectorDailySummary(),
                role: BusinessRole.staff,
                staffOfflineCheck: StaffOfflineCheckResult(
                  allowed: false,
                  daysSinceLastSync: 8,
                ),
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // Staff sees Members, does NOT see Reports/Profit or Business Settings.
      expect(find.byKey(const Key('nav_members')), findsOneWidget);
      expect(find.byKey(const Key('nav_reports')), findsNothing);
      expect(find.byKey(const Key('nav_business_settings')), findsNothing);

      // Tapping Weigh shows sync-required dialog instead of opening weighing.
      await tester.tap(find.byKey(const Key('collector_weigh_now_button')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('staff_offline_blocked_dialog')),
        findsOneWidget,
      );
    },
  );

  testWidgets('UC-26-T3: StaffPinScreen sets and verifies PIN offline', (tester) async {
    final pinStore = InMemoryDevicePinStore();
    String? verifiedAccount;

    await tester.pumpWidget(
      _wrap(
        StaffPinScreen(
          businessId: 'biz-1',
          onVerified: (id, _) => verifiedAccount = id,
        ),
        overrides: [
          devicePinStoreProvider.overrideWithValue(pinStore),
          clockProvider.overrideWithValue(
            _FixedClock(DateTime.utc(2026, 12, 29, 8)),
          ),
          sessionControllerProvider.overrideWith(
            () => _TestSessionController(
              const UserSession(
                accountId: 'staff-1',
                name: 'Rudi',
                deviceId: 'dev-1',
                deviceCode: 'STF1',
                signedInAt: '2026-12-29T08:00:00Z',
                activeMode: AppMode.collector,
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('staff_pin_input')), '2468');
    await tester.tap(find.byKey(const Key('staff_pin_set_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('staff_pin_user_staff-1')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('staff_pin_input')), '2468');
    await tester.tap(find.byKey(const Key('staff_pin_verify_button')));
    await tester.pumpAndSettle();

    expect(verifiedAccount, 'staff-1');
  });

  testWidgets(
    'UC-26-T4: ScaleCalibrationScreen and StaffCorrectionReportScreen work offline',
    (tester) async {
      final fakeRepo = _FakeStaffRepository(
        stats: const [
          StaffCorrectionStats(
            staffAccountId: 'staff-1',
            staffName: 'Rudi',
            totalReceipts: 10,
            correctedReceipts: 1,
            cancelledReceipts: 0,
            issueRateBp: 1000,
          ),
        ],
      );

      await tester.pumpWidget(
        _wrap(
          const ScaleCalibrationScreen(businessId: 'biz-1'),
          overrides: [
            staffRepositoryProvider.overrideWithValue(fakeRepo),
          ],
        ),
      );
      await tester.pumpAndSettle();

      await setDateField(
        tester,
        find.byKey(const Key('scale_calibration_date_field')),
        '2026-01-15',
      );
      await setDateField(
        tester,
        find.byKey(const Key('scale_calibration_valid_until_field')),
        '2027-01-10',
      );
      await tester.tap(find.byKey(const Key('scale_calibration_save_button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('scale_calibration_status_badge')),
        findsOneWidget,
      );
      expect(find.textContaining('12'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          const StaffCorrectionReportScreen(businessId: 'biz-1'),
          overrides: [
            staffRepositoryProvider.overrideWithValue(fakeRepo),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('staff_correction_row_staff-1')),
        findsOneWidget,
      );
      expect(find.text('Rudi'), findsOneWidget);
      expect(find.text('10%'), findsOneWidget);
    },
  );
}

class _TestSessionController extends SessionController {
  final UserSession _initial;
  _TestSessionController(this._initial);

  @override
  UserSession? build() => _initial;
}
