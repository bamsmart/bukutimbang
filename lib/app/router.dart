import 'package:bukutimbang/app/home_screen.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/consent_screen.dart';
import 'package:bukutimbang/features/account/ui/delete_account_screen.dart';
import 'package:bukutimbang/features/account/ui/devices_screen.dart';
import 'package:bukutimbang/features/account/ui/mode_home_screen.dart';
import 'package:bukutimbang/features/account/ui/profile_screen.dart';
import 'package:bukutimbang/features/account/ui/role_picker_screen.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/account/ui/sign_in_screen.dart';
import 'package:bukutimbang/features/business/ui/business_settings_screen.dart';
import 'package:bukutimbang/features/business/ui/create_business_screen.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/features/deductions/ui/deduction_form_screen.dart';
import 'package:bukutimbang/features/deductions/ui/deductions_screen.dart';
import 'package:bukutimbang/features/members/ui/add_member_screen.dart';
import 'package:bukutimbang/features/members/ui/member_detail_screen.dart';
import 'package:bukutimbang/features/members/ui/members_list_screen.dart';
import 'package:bukutimbang/features/prices/ui/price_calendar_screen.dart';
import 'package:bukutimbang/features/prices/ui/price_form_screen.dart';
import 'package:bukutimbang/features/sync/ui/action_required_screen.dart';
import 'package:bukutimbang/features/weighing/ui/sessions_list_screen.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_screen.dart';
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
const String receiptReviewRoute = '/collector/receipts/review';
const String ownerHomeRoute = '/owner';
const String workerHomeRoute = '/worker';
const String profileRoute = '/profile';
const String devicesRoute = '/profile/devices';
const String deleteAccountRoute = '/profile/delete-account';
const String actionRequiredRoute = '/action-required';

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
        builder: (context, state) {
          final args = state.extra as MemberDetailArgs;
          return MemberDetailScreen(
            businessId: args.businessId,
            memberId: args.memberId,
          );
        },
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
        builder: (context, state) => WeighingScreen(
          args: state.extra as WeighingScreenArgs,
        ),
      ),
      GoRoute(
        path: sessionsListRoute,
        builder: (context, state) => SessionsListScreen(
          businessId: (state.extra as String?) ?? '',
        ),
      ),
      GoRoute(
        path: ownerHomeRoute,
        builder: (context, state) => const ModeHomeScreen(mode: AppMode.owner),
      ),
      GoRoute(
        path: workerHomeRoute,
        builder: (context, state) => const ModeHomeScreen(mode: AppMode.worker),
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
    ],
  );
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

  ref.onDispose(router.dispose);
  return router;
});
