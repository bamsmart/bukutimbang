import 'package:bukutimbang/app/home_screen.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/monitoring/data/monitoring_repository.dart';
import 'package:bukutimbang/features/plot_points/ui/plot_points_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:bukutimbang/features/account/ui/consent_screen.dart';
import 'package:bukutimbang/features/account/ui/delete_account_screen.dart';
import 'package:bukutimbang/features/account/ui/devices_screen.dart';
import 'package:bukutimbang/features/account/ui/profile_screen.dart';
import 'package:bukutimbang/features/account/ui/role_picker_screen.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/account/ui/sign_in_screen.dart';
import 'package:bukutimbang/features/activity/ui/member_activity_screen.dart';
import 'package:bukutimbang/features/business/ui/business_settings_screen.dart';
import 'package:bukutimbang/features/business/ui/create_business_screen.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/collector_reports/ui/collector_reports_screen.dart';
import 'package:bukutimbang/features/debts/ui/add_debt_screen.dart';
import 'package:bukutimbang/features/debts/ui/collector_kasbon_requests_screen.dart';
import 'package:bukutimbang/features/debts/ui/debt_history_screen.dart';
import 'package:bukutimbang/features/debts/ui/due_debts_screen.dart';
import 'package:bukutimbang/features/debts/ui/pay_debt_screen.dart';
import 'package:bukutimbang/features/deductions/ui/deduction_form_screen.dart';
import 'package:bukutimbang/features/deductions/ui/deductions_screen.dart';
import 'package:bukutimbang/features/members/ui/add_member_screen.dart';
import 'package:bukutimbang/features/members/ui/member_detail_screen.dart';
import 'package:bukutimbang/features/members/ui/members_list_screen.dart';
import 'package:bukutimbang/features/payments/ui/duplicate_payments_screen.dart';
import 'package:bukutimbang/features/payments/ui/multi_pay_screen.dart';
import 'package:bukutimbang/features/payments/ui/pay_receipt_screen.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart' show formatYmdUtc;
import 'package:bukutimbang/features/calendar/ui/calendar_screen.dart';
import 'package:bukutimbang/features/calendar/ui/schedule_settings_screen.dart';
import 'package:bukutimbang/features/calendar/ui/task_detail_screen.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/expenses/ui/budget_actual_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expenses_screen.dart';
import 'package:bukutimbang/features/expenses/ui/pay_reimbursement_screen.dart';
import 'package:bukutimbang/features/factory_sales/ui/factory_sales_screen.dart';
import 'package:bukutimbang/features/factory_sales/ui/record_factory_sale_screen.dart';
import 'package:bukutimbang/features/garden/data/report_inspection_loader.dart';
import 'package:bukutimbang/features/garden/ui/inspect_report_screen.dart';
import 'package:bukutimbang/features/garden/ui/reject_plot_receipt_screen.dart';
import 'package:bukutimbang/features/kasbon/ui/plot_kasbon_screen.dart';
import 'package:bukutimbang/features/monitoring/ui/plot_detail_screen.dart';
import 'package:bukutimbang/features/notifications/ui/answer_idle_screen.dart';
import 'package:bukutimbang/features/notifications/ui/notifications_screen.dart';
import 'package:bukutimbang/features/oversight/ui/oversight_summary_screen.dart';
import 'package:bukutimbang/features/owner_reports/ui/owner_net_report_screen.dart';
import 'package:bukutimbang/features/plots/ui/owner_plots_screen.dart';
import 'package:bukutimbang/features/plots/ui/plot_qr_screen.dart';
import 'package:bukutimbang/features/plots/ui/plot_settings_screen.dart';
import 'package:bukutimbang/features/plots/ui/register_plot_screen.dart';
import 'package:bukutimbang/features/plots/ui/worker_agreement_screen.dart';
import 'package:bukutimbang/features/plots/ui/worker_home_screen.dart';
import 'package:bukutimbang/features/points/ui/points_screen.dart';
import 'package:bukutimbang/features/points/ui/weekly_checkin_screen.dart';
import 'package:bukutimbang/features/prices/ui/price_calendar_screen.dart';
import 'package:bukutimbang/features/prices/ui/price_form_screen.dart';
import 'package:bukutimbang/features/receipts/ui/price_pending_list_screen.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_correction_screen.dart';
import 'package:bukutimbang/features/receipts/ui/receipt_review_screen.dart';
import 'package:bukutimbang/features/remittances/ui/check_remittance_screen.dart';
import 'package:bukutimbang/features/remittances/ui/send_remittance_screen.dart';
import 'package:bukutimbang/features/settlement/ui/plot_status_screen.dart';
import 'package:bukutimbang/features/settlement/ui/settlement_screen.dart';
import 'package:bukutimbang/features/settlement/ui/stop_tenancy_screen.dart';
import 'package:bukutimbang/features/staff/ui/scale_calibration_screen.dart';
import 'package:bukutimbang/features/staff/ui/staff_correction_report_screen.dart';
import 'package:bukutimbang/features/staff/ui/staff_list_screen.dart';
import 'package:bukutimbang/features/staff/ui/staff_pin_screen.dart';
import 'package:bukutimbang/features/sync/ui/action_required_screen.dart';
import 'package:bukutimbang/features/verification/ui/external_verification_screen.dart';
import 'package:bukutimbang/features/weighing/ui/sessions_list_screen.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_screen.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_session_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const String initialRoute = '/';
const String signInRoute = '/sign-in';
const String consentRoute = '/consent';
const String rolePickerRoute = '/role-picker';
const String collectorHomeRoute = '/collector';
const String createBusinessRoute = '/collector/create-business';
const String businessSettingsRoute = '/collector/settings';
const String membersListRoute = '/collector/members';
const String addMemberRoute = '/collector/members/add';
const String memberDetailRoute = '/collector/members/detail';
const String pricesCalendarRoute = '/collector/prices';
const String priceFormRoute = '/collector/prices/add';
const String deductionsRoute = '/collector/deductions';
const String deductionFormRoute = '/collector/deductions/add';
const String weighingRoute = '/collector/weighing';
const String sessionsListRoute = '/collector/sessions';
const String weighingSessionRoute = '/collector/sessions/open';
const String receiptReviewRoute = '/collector/receipts/review';
const String payReceiptRoute = '/collector/receipts/pay';
const String multiPayRoute = '/collector/payments/multi';
const String duplicatePaymentsRoute = '/collector/payments/duplicates';
const String pricePendingListRoute = '/collector/receipts/price-pending';
const String receiptCorrectionRoute = '/collector/receipts/correct';
const String collectorReportsRoute = '/collector/reports';
const String memberDebtRoute = '/collector/members/debt';
const String addDebtRoute = '/collector/members/debt/add';
const String payDebtRoute = '/collector/members/debt/pay';
const String ownerHomeRoute = '/owner';
const String registerPlotRoute = '/owner/plots/register';
const String workerHomeRoute = '/worker';
const String workerAgreementRoute = '/worker/agreement';
const String plotQrRoute = '/plots/qr';
const String rejectPlotReceiptRoute = '/garden/reject-receipt';
const String sendRemittanceRoute = '/remittances/send';
const String inspectReportRoute = '/garden/inspect';
const String checkRemittanceRoute = '/remittances/check/:remittanceId';

/// Path of the page where one remittance is checked and confirmed.
String checkRemittancePath(String remittanceId) =>
    '/remittances/check/$remittanceId';
const String oversightSummaryRoute = '/oversight/summary';
const String plotDetailRoute = '/owner/plots/detail';
const String plotSettingsRoute = '/owner/plots/settings';
const String notificationsRoute = '/notifications';
const String answerIdleRoute = '/garden/answer-idle';
const String calendarRoute = '/garden/calendar';
const String taskDetailRoute = '/garden/calendar/task';
const String scheduleSettingsRoute = '/garden/calendar/settings';
const String expensesRoute = '/garden/expenses';
const String plotPointsRoute = '/garden/points-check';
const String addExpenseRoute = '/garden/expenses/add';
const String budgetActualRoute = '/garden/expenses/budget';
const String payReimbursementRoute = '/garden/expenses/reimbursement';
const String ownerNetReportRoute = '/owner/reports/net-income';
const String stopTenancyRoute = '/garden/tenancy/stop';
const String settlementRoute = '/garden/tenancy/settlement';
const String plotStatusRoute = '/owner/plots/status';
const String profileRoute = '/profile';
const String devicesRoute = '/profile/devices';
const String deleteAccountRoute = '/profile/delete-account';
const String actionRequiredRoute = '/action-required';
const String staffListRoute = '/collector/staff';
const String staffPinRoute = '/collector/staff/pin';
const String staffCorrectionReportRoute = '/collector/staff/corrections';
const String scaleCalibrationRoute = '/collector/staff/calibration';
const String factorySalesRoute = '/collector/factory-sales';
const String recordFactorySaleRoute = '/collector/factory-sales/record';
const String memberActivityRoute = '/collector/activity';
const String dueDebtsRoute = '/collector/debts/due';
const String externalVerificationRoute = '/owner/plots/external-verification';
const String weeklyCheckinRoute = '/garden/weekly-checkin';
const String pointsRoute = '/garden/points';
const String plotKasbonRoute = '/garden/kasbon';
const String collectorKasbonRoute = '/collector/kasbon';

/// Resolves the home route for a given [AppMode].
String routeForMode(AppMode mode) {
  return switch (mode) {
    AppMode.collector => collectorHomeRoute,
    AppMode.owner => ownerHomeRoute,
    AppMode.worker => workerHomeRoute,
  };
}

/// Pure redirect function for UC-01-T3 & UC-03-T1:
/// - Not signed in or device revoked -> `/sign-in`
/// - Signed in without accepted current consent version -> `/consent` (K1)
/// - Signed in with pending invite link -> invite route (skips role picker)
/// - Signed in without chosen mode -> `/role-picker`
/// - Signed in with chosen mode -> last mode home (works offline)
String? resolveSessionRedirect({
  required UserSession? session,
  required String currentLocation,
  String requiredConsentVersion = currentConsentVersion,
  String? pendingInviteRoute,
}) {
  if (session == null || session.isDeviceRevoked) {
    return currentLocation == signInRoute ? null : signInRoute;
  }

  if (session.needsConsent(requiredConsentVersion)) {
    return currentLocation == consentRoute ? null : consentRoute;
  }

  if (pendingInviteRoute != null && pendingInviteRoute.isNotEmpty) {
    if (currentLocation == signInRoute ||
        currentLocation == consentRoute ||
        currentLocation == initialRoute ||
        currentLocation == rolePickerRoute) {
      return pendingInviteRoute;
    }
    return null;
  }

  final activeMode = session.activeMode;
  if (activeMode == null) {
    return currentLocation == rolePickerRoute ? null : rolePickerRoute;
  }

  final targetHome = routeForMode(activeMode);
  if (currentLocation == initialRoute ||
      currentLocation == signInRoute ||
      currentLocation == consentRoute ||
      currentLocation == rolePickerRoute) {
    return targetHome;
  }
  return null;
}

GoRouter createRouter({
  UserSession? Function()? readSession,
  String Function()? readRequiredConsentVersion,
  String? Function()? readPendingInvite,
}) {
  return GoRouter(
    initialLocation: initialRoute,
    errorBuilder: (context, state) => const _RouteFallbackScreen(),
    redirect: (context, state) {
      if (readSession == null) return null;
      return resolveSessionRedirect(
        session: readSession(),
        currentLocation: state.matchedLocation,
        requiredConsentVersion:
            readRequiredConsentVersion?.call() ?? currentConsentVersion,
        pendingInviteRoute: readPendingInvite?.call(),
      );
    },
    routes: [
      GoRoute(
        path: initialRoute,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: signInRoute,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: consentRoute,
        builder: (context, state) => const ConsentScreen(),
      ),
      GoRoute(
        path: rolePickerRoute,
        builder: (context, state) => const RolePickerScreen(),
      ),
      GoRoute(
        path: collectorHomeRoute,
        builder: (context, state) => const CollectorHomeScreen(),
      ),
      GoRoute(
        path: createBusinessRoute,
        builder: (context, state) => const CreateBusinessScreen(),
      ),
      GoRoute(
        path: businessSettingsRoute,
        builder: (context, state) => BusinessSettingsScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: membersListRoute,
        builder: (context, state) => MembersListScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: addMemberRoute,
        builder: (context, state) => AddMemberScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: memberDetailRoute,
        builder: (context, state) => _withExtra<MemberDetailArgs>(
          state.extra,
          (args) => MemberDetailScreen(
            businessId: args.businessId,
            memberId: args.memberId,
          ),
        ),
      ),
      GoRoute(
        path: pricesCalendarRoute,
        builder: (context, state) => PriceCalendarScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: priceFormRoute,
        builder: (context, state) => PriceFormScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: deductionsRoute,
        builder: (context, state) => DeductionsScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: deductionFormRoute,
        builder: (context, state) => DeductionFormScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: weighingRoute,
        builder: (context, state) => _withExtra<WeighingScreenArgs>(
          state.extra,
          (args) => WeighingScreen(args: args),
        ),
      ),
      GoRoute(
        path: sessionsListRoute,
        builder: (context, state) => SessionsListScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: weighingSessionRoute,
        builder: (context, state) => _withExtra<WeighingSessionArgs>(
          state.extra,
          (args) => WeighingSessionScreen(args: args),
        ),
      ),
      GoRoute(
        path: receiptReviewRoute,
        builder: (context, state) => ReceiptReviewScreen(
          receiptId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: payReceiptRoute,
        builder: (context, state) => PayReceiptScreen(
          receiptId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: multiPayRoute,
        builder: (context, state) => _withExtra<MemberDebtArgs>(
          state.extra,
          (args) => MultiPayScreen(
            businessId: args.businessId,
            memberId: args.memberId,
          ),
        ),
      ),
      GoRoute(
        path: duplicatePaymentsRoute,
        builder: (context, state) => DuplicatePaymentsScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: pricePendingListRoute,
        builder: (context, state) => PricePendingListScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: receiptCorrectionRoute,
        builder: (context, state) => ReceiptCorrectionScreen(
          receiptId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: collectorReportsRoute,
        builder: (context, state) {
          final extra = state.extra;
          if (extra is CollectorReportsArgs) {
            return CollectorReportsScreen(
              businessId: extra.businessId,
              initialTabIndex: extra.initialTabIndex,
            );
          }
          return CollectorReportsScreen(
            businessId: (extra as String?) ?? '',
          );
        },
      ),
      GoRoute(
        path: memberDebtRoute,
        builder: (context, state) => _withExtra<MemberDebtArgs>(
          state.extra,
          (args) => DebtHistoryScreen(
            businessId: args.businessId,
            memberId: args.memberId,
          ),
        ),
      ),
      GoRoute(
        path: addDebtRoute,
        builder: (context, state) => _withExtra<MemberDebtArgs>(
          state.extra,
          (args) => AddDebtScreen(
            businessId: args.businessId,
            memberId: args.memberId,
          ),
        ),
      ),
      GoRoute(
        path: payDebtRoute,
        builder: (context, state) => _withExtra<MemberDebtArgs>(
          state.extra,
          (args) => PayDebtScreen(
            businessId: args.businessId,
            memberId: args.memberId,
          ),
        ),
      ),
      GoRoute(
        path: ownerHomeRoute,
        builder: (context, state) => const OwnerPlotsScreen(),
      ),
      GoRoute(
        path: registerPlotRoute,
        builder: (context, state) => const RegisterPlotScreen(),
      ),
      GoRoute(
        path: plotSettingsRoute,
        builder: (context, state) => _withExtra<String>(
          state.extra,
          (plotId) => PlotSettingsScreen(plotId: plotId),
        ),
      ),
      GoRoute(
        path: workerHomeRoute,
        builder: (context, state) => const WorkerHomeScreen(),
      ),
      GoRoute(
        path: workerAgreementRoute,
        builder: (context, state) => WorkerAgreementScreen(
          tenancyId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: plotQrRoute,
        builder: (context, state) => _withExtra<PlotQrScreenArgs>(
          state.extra,
          (args) => PlotQrScreen(args: args),
        ),
      ),
      GoRoute(
        path: rejectPlotReceiptRoute,
        builder: (context, state) => RejectPlotReceiptScreen(
          plotReceiptId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: sendRemittanceRoute,
        builder: (context, state) => _withExtra<SendRemittanceArgs>(
          state.extra,
          (args) => SendRemittanceScreen(args: args),
          orElse: () => const _ModeHomeScreen(),
        ),
      ),
      GoRoute(
        path: inspectReportRoute,
        builder: (context, state) => _withExtra<InspectReportArgs>(
          state.extra,
          (args) => InspectReportScreen(args: args),
          orElse: () => _InspectReportByIdScreen(
            plotReceiptId: state.uri.queryParameters['receiptId'],
          ),
        ),
      ),
      GoRoute(
        path: checkRemittanceRoute,
        builder: (context, state) => CheckRemittanceScreen(
          remittanceId: state.pathParameters['remittanceId'] ?? '',
        ),
      ),
      GoRoute(
        path: oversightSummaryRoute,
        builder: (context, state) => _withExtra<OversightSummaryArgs>(
          state.extra,
          (args) => OversightSummaryScreen(args: args),
        ),
      ),
      GoRoute(
        path: plotDetailRoute,
        builder: (context, state) => _withExtra<PlotDetailArgs>(
          state.extra,
          (args) => PlotDetailScreen(args: args),
        ),
      ),
      GoRoute(
        path: notificationsRoute,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: answerIdleRoute,
        builder: (context, state) => _withExtra<AnswerIdleArgs>(
          state.extra,
          (args) => AnswerIdleScreen(args: args),
          orElse: () => _TenancyByLinkScreen(
            tenancyId: state.uri.queryParameters['tenancyId'],
            builder: (tenancy, _) => AnswerIdleScreen(
              args: AnswerIdleArgs(
                plotId: tenancy.plotId,
                tenancyId: tenancy.tenancyId,
                plotName: tenancy.plotName,
                idleDays: tenancy.maxIdleDays,
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: calendarRoute,
        builder: (context, state) => _withExtra<CalendarScreenArgs>(
          state.extra,
          (args) => CalendarScreen(args: args),
          orElse: () => _CalendarByLinkScreen(
            plotId: state.uri.queryParameters['plotId'],
          ),
        ),
      ),
      GoRoute(
        path: taskDetailRoute,
        builder: (context, state) => _withExtra<TaskDetailArgs>(
          state.extra,
          (args) => TaskDetailScreen(args: args),
        ),
      ),
      GoRoute(
        path: scheduleSettingsRoute,
        builder: (context, state) => _withExtra<ScheduleSettingsArgs>(
          state.extra,
          (args) => ScheduleSettingsScreen(args: args),
        ),
      ),
      GoRoute(
        path: expensesRoute,
        builder: (context, state) => _withExtra<ExpensesScreenArgs>(
          state.extra,
          (args) => ExpensesScreen(args: args),
          orElse: () => _TenancyByLinkScreen(
            tenancyId: state.uri.queryParameters['tenancyId'],
            builder: (tenancy, session) => ExpensesScreen(
              args: ExpensesScreenArgs(
                plotId: tenancy.plotId,
                tenancyId: tenancy.tenancyId,
                plotName: tenancy.plotName,
                plotShareOwnerBp: tenancy.ownerShareBp,
                isOwner: tenancy.ownerAccountId == session.accountId,
                actorAccountId: session.accountId,
                deviceCode: session.deviceCode,
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: plotPointsRoute,
        builder: (context, state) => _withExtra<PlotPointsArgs>(
          state.extra,
          (args) => PlotPointsScreen(args: args),
          orElse: () => _TenancyByLinkScreen(
            tenancyId: state.uri.queryParameters['tenancyId'],
            builder: (tenancy, session) => PlotPointsScreen(
              args: PlotPointsArgs(
                plotId: tenancy.plotId,
                plotName: tenancy.plotName,
                tenancyId: tenancy.tenancyId,
                isOwner: tenancy.ownerAccountId == session.accountId,
                actorAccountId: session.accountId,
                deviceCode: session.deviceCode,
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: addExpenseRoute,
        builder: (context, state) => _withExtra<AddExpenseArgs>(
          state.extra,
          (args) => AddExpenseScreen(args: args),
        ),
      ),
      GoRoute(
        path: budgetActualRoute,
        builder: (context, state) => _withExtra<BudgetActualArgs>(
          state.extra,
          (args) => BudgetActualScreen(args: args),
        ),
      ),
      GoRoute(
        path: payReimbursementRoute,
        builder: (context, state) => _withExtra<PayReimbursementArgs>(
          state.extra,
          (args) => PayReimbursementScreen(args: args),
        ),
      ),
      GoRoute(
        path: ownerNetReportRoute,
        builder: (context, state) => _withExtra<OwnerNetReportArgs>(
          state.extra,
          (args) => OwnerNetReportScreen(args: args),
        ),
      ),
      GoRoute(
        path: stopTenancyRoute,
        builder: (context, state) => _withExtra<StopTenancyArgs>(
          state.extra,
          (args) => StopTenancyScreen(args: args),
          orElse: () => _TenancyByLinkScreen(
            tenancyId: state.uri.queryParameters['tenancyId'],
            builder: (tenancy, session) => StopTenancyScreen(
              args: StopTenancyArgs(
                plotId: tenancy.plotId,
                tenancyId: tenancy.tenancyId,
                plotName: tenancy.plotName,
                workerName: tenancy.workerName,
                isOwner: tenancy.ownerAccountId == session.accountId,
                stopRequestedAtIso: tenancy.stopRequestedAt,
                actorAccountId: session.accountId,
                deviceCode: session.deviceCode,
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        path: settlementRoute,
        builder: (context, state) => _withExtra<SettlementScreenArgs>(
          state.extra,
          (args) => SettlementScreen(args: args),
        ),
      ),
      GoRoute(
        path: plotStatusRoute,
        builder: (context, state) => _withExtra<PlotStatusScreenArgs>(
          state.extra,
          (args) => PlotStatusScreen(args: args),
        ),
      ),
      GoRoute(
        path: profileRoute,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: devicesRoute,
        builder: (context, state) => const DevicesScreen(),
      ),
      GoRoute(
        path: deleteAccountRoute,
        builder: (context, state) => const DeleteAccountScreen(),
      ),
      GoRoute(
        path: actionRequiredRoute,
        builder: (context, state) => const ActionRequiredScreen(),
      ),
      GoRoute(
        path: staffListRoute,
        builder: (context, state) => StaffListScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: staffPinRoute,
        builder: (context, state) => StaffPinScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: staffCorrectionReportRoute,
        builder: (context, state) => StaffCorrectionReportScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: scaleCalibrationRoute,
        builder: (context, state) => ScaleCalibrationScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: factorySalesRoute,
        builder: (context, state) => FactorySalesScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: recordFactorySaleRoute,
        builder: (context, state) => RecordFactorySaleScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: memberActivityRoute,
        builder: (context, state) => MemberActivityScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: dueDebtsRoute,
        builder: (context, state) => DueDebtsScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: externalVerificationRoute,
        builder: (context, state) => _withExtra<ExternalVerificationScreenArgs>(
          state.extra,
          (args) => ExternalVerificationScreen(args: args),
        ),
      ),
      GoRoute(
        path: weeklyCheckinRoute,
        builder: (context, state) => WeeklyCheckinScreen(
          args: (state.extra as WeeklyCheckinScreenArgs?) ??
              const WeeklyCheckinScreenArgs(),
        ),
      ),
      GoRoute(
        path: pointsRoute,
        builder: (context, state) => _withExtra<PointsScreenArgs>(
          state.extra,
          (args) => PointsScreen(args: args),
        ),
      ),
      GoRoute(
        path: plotKasbonRoute,
        builder: (context, state) => _withExtra<PlotKasbonScreenArgs>(
          state.extra,
          (args) => PlotKasbonScreen(args: args),
        ),
      ),
      GoRoute(
        path: collectorKasbonRoute,
        builder: (context, state) {
          final extra = state.extra;
          if (extra is CollectorKasbonRequestsArgs) {
            return CollectorKasbonRequestsScreen(args: extra);
          }
          return CollectorKasbonRequestsScreen(
            args: CollectorKasbonRequestsArgs(
              businessId: (extra as String?) ?? '',
            ),
          );
        },
      ),
      // ── Parameterized ID routes for notification deep links (`ENH-07`) ──
      GoRoute(
        path: '/owner/plots/points/:tenancyId',
        builder: (context, state) => _PointsByIdScreen(
          tenancyId: state.pathParameters['tenancyId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/owner/plots/:plotId',
        builder: (context, state) => _PlotDetailByIdScreen(
          plotId: state.pathParameters['plotId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/settlement/:tenancyId',
        builder: (context, state) => _SettlementByIdScreen(
          tenancyId: state.pathParameters['tenancyId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/garden/kasbon/:tenancyId',
        builder: (context, state) => _PlotKasbonByIdScreen(
          tenancyId: state.pathParameters['tenancyId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/collector/kasbon/:businessId',
        builder: (context, state) => CollectorKasbonRequestsScreen(
          args: CollectorKasbonRequestsArgs(
            businessId: state.pathParameters['businessId'] ?? '',
          ),
        ),
      ),
    ],
  );
}

Widget _withExtra<T>(
  Object? extra,
  Widget Function(T args) builder, {
  Widget Function()? orElse,
}) {
  if (extra is T) {
    return builder(extra);
  }
  return orElse?.call() ?? const _RouteFallbackScreen();
}

/// Home of the current mode. Used when a notification has no single target,
/// for example "the owner changed their bank account": the worker picks the
/// sale to pay from there.
class _ModeHomeScreen extends ConsumerWidget {
  const _ModeHomeScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(sessionControllerProvider)?.activeMode) {
        AppMode.owner => const OwnerPlotsScreen(),
        AppMode.worker => const WorkerHomeScreen(),
        _ => const _RouteFallbackScreen(),
      };
}

class _LinkLoadingScreen extends StatelessWidget {
  const _LinkLoadingScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: const Center(child: CircularProgressIndicator()),
  );
}

/// Opens a report from a notification that only carries its id. Older
/// notifications carry none and land on the home screen.
class _InspectReportByIdScreen extends ConsumerStatefulWidget {
  final String? plotReceiptId;
  const _InspectReportByIdScreen({required this.plotReceiptId});

  @override
  ConsumerState<_InspectReportByIdScreen> createState() =>
      _InspectReportByIdScreenState();
}

class _InspectReportByIdScreenState
    extends ConsumerState<_InspectReportByIdScreen> {
  late final Future<InspectReportArgs?> _args = _load();

  Future<InspectReportArgs?> _load() async {
    final id = widget.plotReceiptId;
    if (id == null || id.isEmpty) return null;
    return loadInspectReportArgs(
      ref.read(databaseProvider),
      plotReceiptId: id,
      accountId: ref.read(sessionControllerProvider)?.accountId ?? '',
      nowUtc: ref.read(clockProvider).nowUtc(),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _args,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const _LinkLoadingScreen();
      }
      final args = snapshot.data;
      return args == null
          ? const _ModeHomeScreen()
          : InspectReportScreen(args: args);
    },
  );
}

class _CalendarByLinkScreen extends ConsumerWidget {
  final String? plotId;
  const _CalendarByLinkScreen({required this.plotId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    if (session == null) return const _RouteFallbackScreen();
    return CalendarScreen(
      args: CalendarScreenArgs(
        plotId: plotId,
        isOwner: session.activeMode == AppMode.owner,
        actorAccountId: session.accountId,
        deviceCode: session.deviceCode,
      ),
    );
  }
}

typedef _LinkedTenancy = ({
  String tenancyId,
  String plotId,
  String plotName,
  String workerName,
  String ownerAccountId,
  int maxIdleDays,
  int ownerShareBp,
  String? stopRequestedAt,
});

/// Opens a page about one tenancy from a notification. Without an id it only
/// guesses when the worker has exactly one active plot.
class _TenancyByLinkScreen extends ConsumerStatefulWidget {
  final String? tenancyId;
  final Widget Function(_LinkedTenancy tenancy, UserSession session) builder;
  const _TenancyByLinkScreen({required this.tenancyId, required this.builder});

  @override
  ConsumerState<_TenancyByLinkScreen> createState() =>
      _TenancyByLinkScreenState();
}

class _TenancyByLinkScreenState extends ConsumerState<_TenancyByLinkScreen> {
  late final Future<_LinkedTenancy?> _tenancy = _load();

  Future<_LinkedTenancy?> _load() async {
    final id = widget.tenancyId ?? '';
    final rows = await ref.read(databaseProvider).getAll(
      '''
      SELECT g.id, g.lahan_id, g.nama_penggarap, g.diajukan_berhenti_pada,
             l.nama, l.pemilik_akun_id, l.batas_hari_kosong,
             (SELECT a.bagian_pemilik_bp FROM aturan_bagi a
              WHERE a.garapan_id = g.id
                AND a.disetujui_pemilik_pada IS NOT NULL
                AND a.disetujui_penggarap_pada IS NOT NULL
                AND a.berlaku_dari <= ?
              ORDER BY a.berlaku_dari DESC, a.dibuat_pada DESC
              LIMIT 1) AS bagian_pemilik_bp
      FROM garapan g
      JOIN lahan l ON l.id = g.lahan_id
      WHERE ${id.isEmpty ? "g.penggarap_akun_id = ? AND g.status = 'aktif'" : 'g.id = ?'}
      ''',
      [
        formatYmdUtc(ref.read(clockProvider).nowUtc().toLocal()),
        if (id.isEmpty)
          ref.read(sessionControllerProvider)?.accountId ?? ''
        else
          id,
      ],
    );
    if (rows.length != 1) return null;
    final row = rows.single;
    return (
      tenancyId: row['id'] as String,
      plotId: row['lahan_id'] as String,
      plotName: row['nama'] as String,
      workerName: (row['nama_penggarap'] as String?) ?? '',
      ownerAccountId: row['pemilik_akun_id'] as String,
      maxIdleDays: (row['batas_hari_kosong'] as int?) ?? 14,
      ownerShareBp: (row['bagian_pemilik_bp'] as int?) ?? 5000,
      stopRequestedAt: row['diajukan_berhenti_pada'] as String?,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    return FutureBuilder(
      future: _tenancy,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _LinkLoadingScreen();
        }
        final tenancy = snapshot.data;
        return tenancy == null || session == null
            ? const _ModeHomeScreen()
            : widget.builder(tenancy, session);
      },
    );
  }
}

class _RouteFallbackScreen extends ConsumerWidget {
  const _RouteFallbackScreen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    final home = session?.activeMode != null
        ? routeForMode(session!.activeMode!)
        : initialRoute;
    return Scaffold(
      key: const Key('route_fallback_screen'),
      appBar: AppBar(title: Text(l10n.routerPageNotFoundTitle)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.routerPageNotFoundBody,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('route_fallback_home_button'),
                onPressed: () => context.go(home),
                child: Text(l10n.routerBackHomeButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlotDetailByIdScreen extends ConsumerWidget {
  final String plotId;
  const _PlotDetailByIdScreen({required this.plotId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.watch(sessionControllerProvider);
    if (session == null || plotId.isEmpty) {
      return const _RouteFallbackScreen();
    }
    return FutureBuilder(
      future: ref
          .read(monitoringRepositoryProvider)
          .loadOwnerHomeSummary(ownerAccountId: session.accountId),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.monitorPlotDetailTitle)),
            body: Center(child: Text(l10n.routerLoadingPage)),
          );
        }
        final cards = snapshot.data?.plots ?? const [];
        for (final card in cards) {
          if (card.plotDetail.plot.id == plotId) {
            return PlotDetailScreen(
              args: PlotDetailArgs(
                card: card,
                isOwner: session.activeMode == AppMode.owner,
              ),
            );
          }
        }
        return const _RouteFallbackScreen();
      },
    );
  }
}

class _SettlementByIdScreen extends ConsumerWidget {
  final String tenancyId;
  const _SettlementByIdScreen({required this.tenancyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    if (tenancyId.isEmpty) return const _RouteFallbackScreen();
    return SettlementScreen(
      args: SettlementScreenArgs(
        tenancyId: tenancyId,
        isOwner: session?.activeMode == AppMode.owner,
        actorAccountId: session?.accountId ?? '',
        deviceCode: session?.deviceCode ?? '',
      ),
    );
  }
}

class _PointsByIdScreen extends ConsumerWidget {
  final String tenancyId;
  const _PointsByIdScreen({required this.tenancyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    if (tenancyId.isEmpty) return const _RouteFallbackScreen();
    final now = ref.read(clockProvider).localToday();
    final ym =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    return PointsScreen(
      args: PointsScreenArgs(
        tenancyId: tenancyId,
        monthYm: ym,
        isOwner: session?.activeMode == AppMode.owner,
      ),
    );
  }
}

class _PlotKasbonByIdScreen extends ConsumerWidget {
  final String tenancyId;
  const _PlotKasbonByIdScreen({required this.tenancyId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    if (tenancyId.isEmpty) return const _RouteFallbackScreen();
    return PlotKasbonScreen(
      args: PlotKasbonScreenArgs(
        tenancyId: tenancyId,
        isOwner: session?.activeMode == AppMode.owner,
      ),
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter(
    readSession: () => ref.read(sessionControllerProvider),
    readRequiredConsentVersion: () => ref.read(requiredConsentVersionProvider),
    readPendingInvite: () => ref.read(pendingInviteRouteProvider),
  );

  ref.listen<UserSession?>(sessionControllerProvider, (_, _) {
    router.refresh();
  });
  ref.listen<String?>(pendingInviteRouteProvider, (_, _) {
    router.refresh();
  });
  ref.listen<String>(requiredConsentVersionProvider, (_, _) {
    router.refresh();
  });

  ref.onDispose(router.dispose);
  return router;
});
