import 'purchase.dart' show PaidWith, paidWithToStr, paidWithFromStr;

export 'purchase.dart' show PaidWith, paidWithLabel;

/// Stored as text (the enum's name), so adding values needs no schema
/// change. `airtime` is kept so older entries still read correctly; it is
/// no longer offered as a tile.
enum ExpenseCategory { transport, zesco, rent, wages, food, airtime, other }

/// The categories shown as tiles on the Expenses screen, in order.
const kExpenseTiles = [
  ExpenseCategory.transport,
  ExpenseCategory.zesco,
  ExpenseCategory.rent,
  ExpenseCategory.wages,
  ExpenseCategory.food,
  ExpenseCategory.other,
];

String expenseCategoryToStr(ExpenseCategory c) => c.name;

ExpenseCategory expenseCategoryFromStr(String s) =>
    ExpenseCategory.values.firstWhere((c) => c.name == s, orElse: () => ExpenseCategory.other);

String expenseCategoryLabel(ExpenseCategory c) {
  switch (c) {
    case ExpenseCategory.transport:
      return 'Transport';
    case ExpenseCategory.zesco:
      return 'ZESCO';
    case ExpenseCategory.rent:
      return 'Rent';
    case ExpenseCategory.wages:
      return 'Wages';
    case ExpenseCategory.food:
      return 'Food';
    case ExpenseCategory.airtime:
      return 'Airtime';
    case ExpenseCategory.other:
      return 'Other';
  }
}

class Expense {
  final int? id;
  final DateTime timestamp;
  final ExpenseCategory category;
  final double amount;
  final String? note;
  final PaidWith paidWith;

  Expense({
    this.id,
    DateTime? timestamp,
    required this.category,
    required this.amount,
    this.note,
    this.paidWith = PaidWith.shopCash,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'category': expenseCategoryToStr(category),
        'amount': amount,
        'note': note,
        'payment_method': paidWithToStr(paidWith),
      };

  factory Expense.fromMap(Map<String, dynamic> m) => Expense(
        id: m['id'] as int?,
        timestamp: DateTime.parse(m['timestamp'] as String),
        category: expenseCategoryFromStr(m['category'] as String),
        amount: (m['amount'] as num).toDouble(),
        note: m['note'] as String?,
        paidWith: paidWithFromStr(m['payment_method'] as String?),
      );
}
