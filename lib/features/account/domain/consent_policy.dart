/// Active data-consent policy version. Bumping this string forces existing
/// users to review and accept the updated consent summary on next open (K1).
const String currentConsentVersion = '1.0';

/// Summary of active obligations shown before an account is deleted.
class AccountDeletionSummary {
  final int activeTenancyCount;
  final int activeDebtCount;

  const AccountDeletionSummary({
    this.activeTenancyCount = 0,
    this.activeDebtCount = 0,
  });

  bool get hasActiveObligations =>
      activeTenancyCount > 0 || activeDebtCount > 0;
}

/// Result of attempting to delete an account.
sealed class AccountDeletionResult {
  const AccountDeletionResult();
}

class AccountDeletionSuccess extends AccountDeletionResult {
  const AccountDeletionSuccess();
}

class AccountDeletionOfflineRejected extends AccountDeletionResult {
  const AccountDeletionOfflineRejected();
}

class AccountDeletionFailure extends AccountDeletionResult {
  final String message;
  const AccountDeletionFailure(this.message);
}
