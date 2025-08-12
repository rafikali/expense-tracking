import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ExpenseTile extends StatelessWidget {
  const ExpenseTile({
    super.key,
    required this.title,
    required this.amount,
    required this.category,
    required this.date,
    required this.onDelete,
    this.onTapImage,
    this.hasReceipt = false,
  });

  final String title;
  final double amount;
  final String category;
  final DateTime date;
  final VoidCallback onDelete;
  final VoidCallback? onTapImage;
  final bool hasReceipt;

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('MMM d, h:mm a');
    return Dismissible(
      key: ValueKey('$title-$date-$amount'),
      background: Container(color: Colors.redAccent),
      onDismissed: (_) => onDelete(),
      child: ListTile(
        leading: CircleAvatar(
            child: Icon(hasReceipt ? Icons.receipt_long : Icons.payments)),
        title: Text(title),
        subtitle: Text('${category} • ${df.format(date)}'),
        trailing: Text(
          NumberFormat.currency(symbol: 'Rs ').format(amount),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        onTap: hasReceipt ? onTapImage : null,
      ),
    );
  }
}
