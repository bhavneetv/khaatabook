import 'package:uuid/uuid.dart';
import '../models/transaction.dart';
import 'database_helper.dart';
import 'connectivity_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TransactionService {
  static final _supabase = Supabase.instance.client;
  static final _connectivity = ConnectivityService();
  static const _uuid = Uuid();

  /// Add a new transaction — saves locally, then syncs if online
  static Future<Transaction> addTransaction({
    required String customerId,
    required double amount,
    required String type,
    String? note,
    String? invoiceUrl,
    DateTime? date,
  }) async {
    final userId = _supabase.auth.currentUser!.id;
    final now = DateTime.now();
    final transaction = Transaction(
      id: _uuid.v4(),
      userId: userId,
      customerId: customerId,
      amount: amount,
      type: type,
      note: note,
      invoiceUrl: invoiceUrl,
      date: date ?? now,
      createdAt: now,
      isSynced: false,
    );

    // Save locally first
    await DatabaseHelper.insertTransaction(transaction.toLocalJson());

    // Try to sync remotely
    if (_connectivity.isOnline) {
      try {
        await _supabase.from('transactions').upsert(transaction.toJson());
        await DatabaseHelper.markTransactionSynced(transaction.id);
        return transaction.copyWith(isSynced: true);
      } catch (_) {}
    }

    return transaction;
  }

  /// Update a transaction
  static Future<Transaction> updateTransaction(Transaction tx) async {
    final updated = tx.copyWith(isSynced: false);

    await DatabaseHelper.updateTransaction(updated.toLocalJson());

    if (_connectivity.isOnline) {
      try {
        await _supabase.from('transactions').upsert(updated.toJson());
        await DatabaseHelper.markTransactionSynced(updated.id);
        return updated.copyWith(isSynced: true);
      } catch (_) {}
    }

    return updated;
  }

  /// Delete a transaction
  static Future<void> deleteTransaction(String id) async {
    await DatabaseHelper.deleteTransaction(id);

    if (_connectivity.isOnline) {
      try {
        await _supabase.from('transactions').delete().eq('id', id);
      } catch (_) {}
    }
  }

  /// Get all transactions for current user
  static Future<List<Transaction>> getTransactions() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final results = await DatabaseHelper.getTransactions(userId);
    return results.map((e) => Transaction.fromLocalJson(e)).toList();
  }

  /// Get transactions for a specific customer
  static Future<List<Transaction>> getTransactionsByCustomer(
      String customerId) async {
    final results =
        await DatabaseHelper.getTransactionsByCustomer(customerId);
    return results.map((e) => Transaction.fromLocalJson(e)).toList();
  }

  /// Get filtered transactions
  static Future<List<Transaction>> getFilteredTransactions({
    String? city,
    String? customerId,
    String? type,
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
  }) async {
    var transactions = await getTransactions();

    if (type != null) {
      transactions = transactions.where((t) => t.type == type).toList();
    }

    if (customerId != null) {
      transactions =
          transactions.where((t) => t.customerId == customerId).toList();
    }

    if (startDate != null) {
      transactions =
          transactions.where((t) => t.date.isAfter(startDate)).toList();
    }

    if (endDate != null) {
      transactions = transactions
          .where((t) => t.date.isBefore(endDate.add(const Duration(days: 1))))
          .toList();
    }

    if (searchQuery != null && searchQuery.isNotEmpty) {
      final q = searchQuery.toLowerCase();
      transactions = transactions
          .where((t) =>
              (t.customerName?.toLowerCase().contains(q) ?? false) ||
              (t.note?.toLowerCase().contains(q) ?? false) ||
              t.amount.toString().contains(q))
          .toList();
    }

    return transactions;
  }

  /// Get balance summary
  static Future<Map<String, double>> getBalanceSummary() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return {'advance': 0, 'debt': 0, 'net': 0};

    return await DatabaseHelper.getBalanceSummary(userId);
  }

  /// Get weekly data for charts
  static Future<List<Map<String, dynamic>>> getWeeklyData() async {
    final transactions = await getTransactions();
    final now = DateTime.now();
    final weekAgo = now.subtract(const Duration(days: 7));

    final weeklyTx =
        transactions.where((t) => t.date.isAfter(weekAgo)).toList();

    final Map<int, Map<String, double>> dailyData = {};
    for (int i = 0; i < 7; i++) {
      dailyData[i] = {'advance': 0, 'debt': 0};
    }

    for (final tx in weeklyTx) {
      final dayIndex = now.difference(tx.date).inDays;
      if (dayIndex >= 0 && dayIndex < 7) {
        final key = 6 - dayIndex;
        dailyData[key]![tx.type] =
            (dailyData[key]![tx.type] ?? 0) + tx.amount;
      }
    }

    return dailyData.entries
        .map((e) => {
              'day': e.key,
              'advance': e.value['advance']!,
              'debt': e.value['debt']!,
            })
        .toList()
      ..sort(
          (a, b) => (a['day'] as int).compareTo(b['day'] as int));
  }
}
