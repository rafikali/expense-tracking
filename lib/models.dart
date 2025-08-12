class Room {
  final String id;
  final String name;
  final String code;
  final String ownerUid;

  Room(
      {required this.id,
      required this.name,
      required this.code,
      required this.ownerUid});

  factory Room.fromMap(String id, Map<String, dynamic> m) => Room(
      id: id,
      name: m['name'] ?? '',
      code: m['code'] ?? '',
      ownerUid: m['ownerUid'] ?? '');
}

class Expense {
  final String id;
  final String title;
  final double amount;
  final String category;
  final String payerUid;
  final DateTime createdAt;
  final String? imageUrl;
  final String notes;

  Expense({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.payerUid,
    required this.createdAt,
    this.imageUrl,
    required this.notes,
  });

  factory Expense.fromMap(String id, Map<String, dynamic> m) => Expense(
        id: id,
        title: m['title'] ?? '',
        amount: (m['amount'] ?? 0).toDouble(),
        category: m['category'] ?? 'General',
        payerUid: m['payerUid'] ?? '',
        createdAt: (m['createdAt']?.toDate() ?? DateTime.now()) as DateTime,
        imageUrl: m['imageUrl'],
        notes: m['notes'] ?? '',
      );
}
