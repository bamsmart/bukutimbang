import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';

String expenseStageText(AppLocalizations l10n, ExpenseStage stage) =>
    switch (stage) {
      ExpenseStage.askingPermission => l10n.costStageAsking,
      ExpenseStage.permissionGranted => l10n.costStageGranted,
      ExpenseStage.permissionDenied => l10n.costStageDenied,
      ExpenseStage.waitingApproval => l10n.expenseStatusPending,
      ExpenseStage.approved => l10n.expenseStatusApproved,
      ExpenseStage.rejected => l10n.expenseStatusRejected,
      ExpenseStage.cancelled => l10n.costStageCancelled,
    };
