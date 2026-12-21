import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/expense.dart';
import '../theme.dart';
import '../widgets/kit.dart';

/// Expenses: money the shop paid out that isn't stock. Tap what it was for,
/// type how much, pick how it was paid, save. Today's expenses are listed
/// below with an undo.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

Object expenseIcon(ExpenseCategory c) {
  switch (c) {
    case ExpenseCategory.transport:
      return PhosphorIconsDuotone.bus;
    case ExpenseCategory.zesco:
      return PhosphorIconsDuotone.lightning;
    case ExpenseCategory.rent:
      return PhosphorIconsDuotone.house;
    case ExpenseCategory.wages:
      return PhosphorIconsDuotone.users;
    case ExpenseCategory.food:
      return PhosphorIconsDuotone.forkKnife;
    case ExpenseCategory.airtime:
      return PhosphorIconsDuotone.deviceMobile;
    case ExpenseCategory.other:
      return PhosphorIconsDuotone.dotsThreeCircle;
  }
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  ExpenseCategory? _category;
  PaidWith _paidWith = PaidWith.shopCash;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _amountFocus = FocusNode();
  bool _saving = false;
  List<Expense> _today = [];

  double? get _amount {
    final v = double.tryParse(_amountCtrl.text.replaceAll(',', '').trim());
    return (v == null || v <= 0) ? null : v;
  }

  bool get _dirty => _category != null || _amountCtrl.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    _amountFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final now = DateTime.now();
    final today = await DatabaseHelper.instance.getExpensesSince(DateTime(now.year, now.month, now.day));
    if (mounted) setState(() => _today = today);
  }

  void _pick(ExpenseCategory c) {
    setState(() => _category = c);
    if (_amountCtrl.text.trim().isEmpty) _amountFocus.requestFocus();
  }

  Future<void> _save() async {
    final c = _category;
    final amount = _amount;
    if (c == null || amount == null || _saving) return;
    setState(() => _saving = true);
    final note = _noteCtrl.text.trim();
    final id = await DatabaseHelper.instance.insertExpense(Expense(
      category: c,
      amount: amount,
      note: note.isEmpty ? null : note,
      paidWith: _paidWith,
    ));
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = false;
      _category = null;
      _paidWith = PaidWith.shopCash;
      _amountCtrl.clear();
      _noteCtrl.clear();
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Saved. ${expenseCategoryLabel(c)} ${fmtZMW(amount)}.'),
        duration: const Duration(seconds: 6),
        persist: false, // messages with a button otherwise stay up for good
        action: SnackBarAction(label: 'Undo', onPressed: () => _undoNow(id)),
      ));
    _load();
  }

  /// Undo straight from the "Saved" message: no question, it was just saved.
  Future<void> _undoNow(int expenseId) async {
    await DatabaseHelper.instance.deleteExpense(expenseId);
    if (!mounted) return;
    _say('Undone.');
    _load();
  }

  Future<void> _undo(Expense e) async {
    final ok = await kConfirm(
      context,
      title: 'Undo this?',
      message: 'Use this if it was saved by mistake. '
          '${expenseCategoryLabel(e.category)} ${fmtZMW(e.amount)} will be taken off your expenses.',
      confirmLabel: 'Undo',
      destructive: true,
    );
    if (!ok) return;
    await DatabaseHelper.instance.deleteExpense(e.id!);
    if (!mounted) return;
    _say('Undone.');
    _load();
  }

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _back() async {
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    final leave = await kConfirm(
      context,
      title: 'Leave without saving?',
      message: 'This expense will not be saved.',
      confirmLabel: 'Leave',
      cancelLabel: 'Stay',
    );
    if (leave && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final amount = _amount;
    final String label;
    if (_category == null) {
      label = 'Pick what you paid for';
    } else if (amount == null) {
      label = 'Type how much';
    } else {
      label = 'Save · ${fmtZMW(amount)}';
    }
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Expenses')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text('What did you pay for?', style: KText.title),
            const SizedBox(height: 16),
            for (var i = 0; i < kExpenseTiles.length; i += 2) ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _tile(kExpenseTiles[i])),
                    const SizedBox(width: 12),
                    Expanded(child: i + 1 < kExpenseTiles.length ? _tile(kExpenseTiles[i + 1]) : const SizedBox()),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            Text('How much?', style: KText.tile),
            const SizedBox(height: 8),
            // The question above is plain text; give the box its own name too.
            Semantics(
              label: 'How much, in kwacha',
              child: TextField(
                controller: _amountCtrl,
                focusNode: _amountFocus,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: KText.money(size: 28),
                onChanged: (_) => setState(() {}),
                decoration:
                    InputDecoration(prefixIcon: kMoneyPrefix, prefixIconConstraints: kMoneyPrefixConstraints),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteCtrl,
              textCapitalization: TextCapitalization.sentences,
              style: KText.body,
              decoration: const InputDecoration(labelText: 'Note, if you want'),
            ),
            const SizedBox(height: 20),
            const KSectionLabel('Paid with'),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: KTile(
                      icon: PhosphorIconsDuotone.money,
                      label: 'Shop cash',
                      minHeight: 96,
                      selected: _paidWith == PaidWith.shopCash,
                      onTap: () => setState(() => _paidWith = PaidWith.shopCash),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: KTile(
                      icon: PhosphorIconsDuotone.deviceMobile,
                      label: 'Mobile money',
                      minHeight: 96,
                      selected: _paidWith == PaidWith.mobileMoney,
                      onTap: () => setState(() => _paidWith = PaidWith.mobileMoney),
                    ),
                  ),
                ],
              ),
            ),
            if (_today.isNotEmpty) ...[
              const SizedBox(height: 20),
              const KSectionLabel('Paid today'),
              for (final e in _today) _todayRow(e),
            ],
          ],
        ),
        bottomNavigationBar: KBottomBar(
          child: KPrimaryButton(
            label: label,
            onPressed: _category == null || amount == null || _saving ? null : _save,
          ),
        ),
      ),
    );
  }

  Widget _tile(ExpenseCategory c) => KTile(
        icon: expenseIcon(c),
        label: expenseCategoryLabel(c),
        iconSize: 40,
        minHeight: 104,
        selected: _category == c,
        onTap: () => _pick(c),
      );

  Widget _todayRow(Expense e) {
    final note = e.note?.isNotEmpty == true ? ' · ${e.note}' : '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: KCard(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            KIcon(expenseIcon(e.category), size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${expenseCategoryLabel(e.category)}$note',
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: KText.body),
                  Text('${fmtTime(e.timestamp)} · ${paidWithLabel(e.paidWith)}', style: KText.hint),
                ],
              ),
            ),
            Text(fmtZMW(e.amount), style: KText.money(size: 18, color: KColors.moneyOut)),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: KColors.moneyOut, minimumSize: const Size(64, 48)),
              onPressed: () => _undo(e),
              child: Semantics(
                label: 'Undo ${expenseCategoryLabel(e.category)} ${fmtZMW(e.amount)}',
                excludeSemantics: true,
                child: const Text('Undo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
