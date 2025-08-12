import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/firebase_service.dart';
import '../utils/date.dart';
import '../widgets/expense_tile.dart';
import 'add_expense_sheet.dart';
import 'receipt_view_screen.dart';

class RoomHomeScreen extends StatefulWidget {
  final String roomId;
  final String roomName;
  const RoomHomeScreen(
      {super.key, required this.roomId, required this.roomName});

  @override
  State<RoomHomeScreen> createState() => _RoomHomeScreenState();
}

class _RoomHomeScreenState extends State<RoomHomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = startOfMonth(now);
    final end = endOfMonth(now);
    final svc = FirebaseSvc.I;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.roomName),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Expenses'),
            Tab(text: 'Summary'),
            Tab(text: 'Budgets'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [
          // Expenses
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: svc.monthlyExpensesStream(widget.roomId, start, end),
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = snap.data?.docs ?? [];
              if (docs.isEmpty) {
                return const Center(child: Text('No expenses this month'));
              }
              return ListView.builder(
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final d = docs[i].data();
                  final ts = d['createdAt'];
                  final dt = (ts is Timestamp) ? ts.toDate() : DateTime.now();
// ...
                  final b64 = d['imageB64'] as String?;
                  final hasReceipt = b64 != null && b64.isNotEmpty;

                  return ExpenseTile(
                    title: d['title'] ?? '',
                    amount: (d['amount'] ?? 0).toDouble(),
                    category: d['category'] ?? 'General',
                    date: dt,
                    hasReceipt: hasReceipt,
                    onTapImage: hasReceipt
                        ? () {
                            showDialog(
                              context: context,
                              builder: (_) => Dialog(
                                child: InteractiveViewer(
                                  child: Image.memory(base64Decode(b64)),
                                ),
                              ),
                            );
                          }
                        : null,
                    onDelete: () =>
                        svc.deleteExpense(widget.roomId, docs[i].id),
                  );
                },
              );
            },
          ),

          // Summary
          _SummaryTab(roomId: widget.roomId, start: start, end: end),

          // Budgets
          _BudgetsTab(roomId: widget.roomId),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (_) => AddExpenseSheet(roomId: widget.roomId),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
    );
  }
}

class _SummaryTab extends StatelessWidget {
  const _SummaryTab(
      {required this.roomId, required this.start, required this.end});
  final String roomId;
  final DateTime start;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final svc = FirebaseSvc.I;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: svc.monthlyExpensesStream(roomId, start, end),
      builder: (context, expSnap) {
        final totals = <String, double>{};
        if (expSnap.hasData) {
          for (final d in expSnap.data!.docs) {
            final m = d.data();
            final cat = m['category'] ?? 'General';
            final amt = (m['amount'] ?? 0).toDouble();
            totals[cat] = (totals[cat] ?? 0) + amt;
          }
        }
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: svc.budgetsStream(roomId),
          builder: (context, budSnap) {
            final budgets = <String, double>{};
            if (budSnap.hasData) {
              for (final d in budSnap.data!.docs) {
                budgets[d.id] = (d['limit'] ?? 0).toDouble();
              }
            }
            final cats = {...totals.keys, ...budgets.keys}.toList()..sort();
            if (cats.isEmpty) return const Center(child: Text('No data yet'));
            final nf = NumberFormat.currency(symbol: 'Rs ');
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final c in cats) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(c,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(nf.format(totals[c] ?? 0)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _BudgetBar(value: totals[c] ?? 0, limit: budgets[c]),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _BudgetBar extends StatelessWidget {
  final double value;
  final double? limit;
  const _BudgetBar({required this.value, required this.limit});

  @override
  Widget build(BuildContext context) {
    final hasLimit = limit != null && limit! > 0;
    final pct = hasLimit ? (value / limit!).clamp(0, 1) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(value: hasLimit ? pct as double : null),
        const SizedBox(height: 4),
        if (hasLimit)
          Text(value > limit!
              ? 'Over budget by ${(value - limit!).toStringAsFixed(0)}'
              : 'Remaining ${(limit! - value).toStringAsFixed(0)}'),
      ],
    );
  }
}

class _BudgetsTab extends StatefulWidget {
  final String roomId;
  const _BudgetsTab({required this.roomId});

  @override
  State<_BudgetsTab> createState() => _BudgetsTabState();
}

class _BudgetsTabState extends State<_BudgetsTab> {
  final _category = TextEditingController();
  final _limit = TextEditingController();

  @override
  void dispose() {
    _category.dispose();
    _limit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final svc = FirebaseSvc.I;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _category,
                  decoration: const InputDecoration(
                      labelText: 'Category', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _limit,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Monthly limit', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () async {
                final cat = _category.text.trim().isEmpty
                    ? 'General'
                    : _category.text.trim();
                final lim = double.tryParse(_limit.text.trim()) ?? 0;
                await svc.setBudget(widget.roomId, cat, lim);
                _category.clear();
                _limit.clear();
              },
              child: const Text('Save'),
            ),
          ),
          const Divider(height: 24),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: svc.budgetsStream(widget.roomId),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];
                if (docs.isEmpty)
                  return const Center(child: Text('No budgets yet'));
                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    return ListTile(
                      title: Text(d.id),
                      trailing: Text((d['limit'] ?? 0).toString()),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
