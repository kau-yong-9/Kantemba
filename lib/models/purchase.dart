/// Where the money for a purchase or expense came from. Stored as text in
/// the `payment_method` column added in DB v2; rows saved before v2 read
/// as [PaidWith.shopCash] (the column's default).
enum PaidWith { shopCash, mobileMoney }

String paidWithToStr(PaidWith p) => p == PaidWith.mobileMoney ? 'mobile_money' : 'cash';

PaidWith paidWithFromStr(String? s) => s == 'mobile_money' ? PaidWith.mobileMoney : PaidWith.shopCash;

String paidWithLabel(PaidWith p) => p == PaidWith.mobileMoney ? 'Mobile money' : 'Shop cash';

class Purchase {
  final int? id;
  final DateTime timestamp;
  final double totalAmount;
  final String? supplier;
  final PaidWith paidWith;

  Purchase({
    this.id,
    DateTime? timestamp,
    required this.totalAmount,
    this.supplier,
    this.paidWith = PaidWith.shopCash,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'total_amount': totalAmount,
        'supplier': supplier,
        'payment_method': paidWithToStr(paidWith),
      };

  factory Purchase.fromMap(Map<String, dynamic> m) => Purchase(
        id: m['id'] as int?,
        timestamp: DateTime.parse(m['timestamp'] as String),
        totalAmount: (m['total_amount'] as num).toDouble(),
        supplier: m['supplier'] as String?,
        paidWith: paidWithFromStr(m['payment_method'] as String?),
      );
}
