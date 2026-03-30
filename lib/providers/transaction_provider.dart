import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/transaction.dart';
import '../services/transaction_service.dart';

final transactionListProvider =
    AsyncNotifierProvider<TransactionListNotifier, List<Transaction>>(
        TransactionListNotifier.new);

class TransactionListNotifier extends AsyncNotifier<List<Transaction>> {
  @override
  Future<List<Transaction>> build() async {
    return await TransactionService.getTransactions();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncData(await TransactionService.getTransactions());
  }

  Future<Transaction> addTransaction({
    required String customerId,
    required double amount,
    required String type,
    String? note,
    String? invoiceUrl,
    DateTime? date,
  }) async {
    final tx = await TransactionService.addTransaction(
      customerId: customerId,
      amount: amount,
      type: type,
      note: note,
      invoiceUrl: invoiceUrl,
      date: date,
    );
    await refresh();
    return tx;
  }

  Future<void> updateTransaction(Transaction tx) async {
    await TransactionService.updateTransaction(tx);
    await refresh();
  }

  Future<void> deleteTransaction(String id) async {
    await TransactionService.deleteTransaction(id);
    await refresh();
  }
}

final balanceSummaryProvider =
    FutureProvider<Map<String, double>>((ref) async {
  // Watch the transaction list so balance recalculates on changes
  ref.watch(transactionListProvider);
  return await TransactionService.getBalanceSummary();
});

final weeklyChartDataProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  ref.watch(transactionListProvider);
  return await TransactionService.getWeeklyData();
});

final customerTransactionsProvider =
    FutureProvider.family<List<Transaction>, String>(
        (ref, customerId) async {
  ref.watch(transactionListProvider);
  return await TransactionService.getTransactionsByCustomer(customerId);
});
