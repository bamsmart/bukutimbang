import 'package:bukutimbang/app/widgets/app_date_field.dart';
import 'package:bukutimbang/app/widgets/app_step_form.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart'
    show computePhotoSha256Hex;
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Asks the owner before buying (`UC-22-T8`, `K8`).
class RequestSpendingScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;
  final String? initialCategory;
  final int? initialAmountRupiah;

  const RequestSpendingScreen({
    super.key,
    required this.args,
    this.initialCategory,
    this.initialAmountRupiah,
  });

  @override
  ConsumerState<RequestSpendingScreen> createState() =>
      _RequestSpendingScreenState();
}

class _RequestSpendingScreenState extends ConsumerState<RequestSpendingScreen> {
  late final _category = TextEditingController(text: widget.initialCategory);
  late final _amount = TextEditingController(
    text: widget.initialAmountRupiah?.toString(),
  );
  TakenPhoto? _photo;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _category.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    final amount = parseTypedRupiah(_amount.text) ?? 0;
    final photo = _photo;
    final missing = _category.text.trim().isEmpty
        ? l10n.costOtherMissing
        : amount <= 0
        ? l10n.costAmountMissing
        : photo == null
        ? l10n.costStatePhotoMissing
        : null;
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(expenseControlsRepositoryProvider).requestSpending(
        plotId: widget.args.plotId,
        tenancyId: widget.args.tenancyId!,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        category: _category.text,
        estimateRupiah: amount,
        // The owner bears it unless the owner changes the share later.
        ownerPortionBp: 10000,
        photoPath: photo!.localPath,
      );
      if (!mounted) return;
      showSavedMessage(context, l10n.costRequestSent);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.costSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppStepForm(
      key: const Key('request_spending_screen'),
      title: l10n.costAskPermissionButton,
      question: l10n.costRequestQuestion,
      buttonKey: const Key('request_spending_send'),
      buttonLabel: l10n.costRequestSend,
      errorText: _error,
      onPressed: _saving ? null : _send,
      children: [
        TextField(
          key: const Key('request_spending_category'),
          controller: _category,
          decoration: InputDecoration(labelText: l10n.costOtherLabel),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('request_spending_amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.costEstimateLabel,
            prefixText: 'Rp',
          ),
        ),
        const SizedBox(height: 12),
        AppPhotoField(
          buttonKey: const Key('request_spending_photo'),
          label: l10n.costStatePhotoButton,
          photo: _photo,
          onTaken: (p) => setState(() => _photo = p),
        ),
      ],
    );
  }
}

/// Adds the real price and the receipt after buying (`UC-22-T8`).
class CompleteSpendingScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;
  final PlotExpense expense;

  const CompleteSpendingScreen({
    super.key,
    required this.args,
    required this.expense,
  });

  @override
  ConsumerState<CompleteSpendingScreen> createState() =>
      _CompleteSpendingScreenState();
}

class _CompleteSpendingScreenState
    extends ConsumerState<CompleteSpendingScreen> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  final _quantity = TextEditingController();
  final _unit = TextEditingController();
  final _date = TextEditingController();
  TakenPhoto? _photo;
  String? _error;
  bool _saving = false;

  bool get _permitted => widget.expense.permissionGrantedAt != null;

  @override
  void initState() {
    super.initState();
    _date.text = formatYmdUtc(ref.read(clockProvider).nowUtc().toLocal());
  }

  @override
  void dispose() {
    for (final c in [_amount, _reason, _quantity, _unit, _date]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final amount = parseTypedRupiah(_amount.text) ?? 0;
    final photo = _photo;
    final rawQty = _quantity.text.trim();
    final qty = parseTypedQuantity(rawQty);
    final missing = amount <= 0
        ? l10n.costAmountMissing
        : photo == null
        ? l10n.costReceiptPhotoMissing
        : !_permitted && _reason.text.trim().isEmpty
        ? l10n.costUrgentReasonMissing
        : rawQty.isNotEmpty && (qty == null || qty == 0)
        ? l10n.costQuantityInvalid
        : null;
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(expenseControlsRepositoryProvider).completeSpending(
        expenseId: widget.expense.id,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        amountRupiah: amount,
        payDateYmd: _date.text,
        receiptPhotoPath: photo!.localPath,
        receiptPhotoSha256: computePhotoSha256Hex(photo.bytes),
        quantity: qty,
        unit: qty == null ? null : _unit.text,
        urgentReason: _reason.text,
      );
      if (!mounted) return;
      showSavedMessage(context, l10n.costSavedMessage);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.costSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AppStepForm(
      key: const Key('complete_spending_screen'),
      title: widget.expense.category,
      question: l10n.costCompleteQuestion,
      buttonKey: const Key('complete_spending_save'),
      buttonLabel: l10n.expenseSaveButton,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        Text(l10n.costEstimateWas(formatRupiah(widget.expense.amountRupiah))),
        const SizedBox(height: 12),
        TextField(
          key: const Key('complete_spending_amount'),
          controller: _amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: l10n.costAmountLabel,
            prefixText: 'Rp',
          ),
        ),
        const SizedBox(height: 12),
        AppPhotoField(
          buttonKey: const Key('complete_spending_photo'),
          label: l10n.costReceiptPhotoButton,
          photo: _photo,
          onTaken: (p) => setState(() => _photo = p),
        ),
        if (!_permitted) ...[
          const SizedBox(height: 12),
          TextField(
            key: const Key('complete_spending_reason'),
            controller: _reason,
            decoration: InputDecoration(labelText: l10n.costUrgentReasonLabel),
          ),
        ],
        const SizedBox(height: 12),
        AppDateField(controller: _date, label: l10n.costPayDateLabel),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const Key('complete_spending_quantity'),
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(labelText: l10n.costQuantityLabel),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _unit,
                decoration: InputDecoration(labelText: l10n.costUnitLabel),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Photographs what actually arrived (`UC-22-T8`, `K10`).
class GoodsArrivedScreen extends ConsumerStatefulWidget {
  final AddExpenseArgs args;
  final PlotExpense expense;

  const GoodsArrivedScreen({
    super.key,
    required this.args,
    required this.expense,
  });

  @override
  ConsumerState<GoodsArrivedScreen> createState() => _GoodsArrivedScreenState();
}

class _GoodsArrivedScreenState extends ConsumerState<GoodsArrivedScreen> {
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  TakenPhoto? _photo;
  bool _mismatch = false;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final photo = _photo;
    final arrived = parseTypedQuantity(_quantity.text);
    final missing = photo == null
        ? l10n.costArrivalPhotoMissing
        : _mismatch && arrived == null
        ? l10n.costArrivedQuantityMissing
        : _mismatch &&
              arrived == widget.expense.quantityBought &&
              _note.text.trim().isEmpty
        ? l10n.costMismatchNoteMissing
        : null;
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(expenseControlsRepositoryProvider).confirmGoodsArrived(
        expenseId: widget.expense.id,
        actorAccountId: widget.args.actorAccountId,
        deviceCode: widget.args.deviceCode,
        photoPath: photo!.localPath,
        arrivedQuantity: _mismatch ? arrived : null,
        mismatchNote: _mismatch ? _note.text : null,
      );
      if (!mounted) return;
      showSavedMessage(context, l10n.costArrivalSaved);
      Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.costSaveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final e = widget.expense;
    return AppStepForm(
      key: const Key('goods_arrived_screen'),
      title: e.category,
      question: l10n.costArrivalQuestion(
        '${formatQuantity(e.quantityBought!)} ${e.unit ?? ''}'.trim(),
      ),
      buttonKey: const Key('goods_arrived_save'),
      buttonLabel: _mismatch ? l10n.costMismatchSave : l10n.costArrivalSave,
      errorText: _error,
      onPressed: _saving ? null : _save,
      children: [
        Text(l10n.costArrivalPhotoHint),
        const SizedBox(height: 12),
        AppPhotoField(
          buttonKey: const Key('goods_arrived_photo'),
          label: l10n.costArrivalPhotoButton,
          photo: _photo,
          onTaken: (p) => setState(() => _photo = p),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          key: const Key('goods_mismatch_switch'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.costMismatchSwitch),
          value: _mismatch,
          onChanged: (v) => setState(() => _mismatch = v),
        ),
        if (_mismatch) ...[
          TextField(
            key: const Key('goods_arrived_quantity'),
            controller: _quantity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: l10n.costArrivedQuantityLabel,
              suffixText: e.unit,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('goods_mismatch_note'),
            controller: _note,
            decoration: InputDecoration(labelText: l10n.costMismatchNoteLabel),
          ),
        ],
      ],
    );
  }
}
