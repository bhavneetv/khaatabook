import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'database_helper.dart';
import 'connectivity_service.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final _supabase = Supabase.instance.client;
  final _connectivity = ConnectivityService();
  bool _isSyncing = false;

  /// Initialize sync listener — auto-sync when coming online
  void initialize() {
    _connectivity.onConnectivityChanged.listen((isOnline) {
      if (isOnline) {
        syncAll();
      }
    });
  }

  /// Sync all unsynced data to Supabase
  Future<void> syncAll() async {
    if (_isSyncing || !_connectivity.isOnline) return;

    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    _isSyncing = true;
    debugPrint('Starting sync...');

    try {
      await _syncCustomers();
      await _syncTransactions();
      await _pullRemoteData(userId);
      debugPrint('Sync completed successfully');
    } catch (e) {
      debugPrint('Sync error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  /// Push unsynced customers to Supabase
  Future<void> _syncCustomers() async {
    final unsyncedCustomers = await DatabaseHelper.getUnsyncedCustomers();

    for (final customerMap in unsyncedCustomers) {
      try {
        final data = Map<String, dynamic>.from(customerMap);
        data.remove('is_synced');

        await _supabase.from('customers').upsert(data);
        await DatabaseHelper.markCustomerSynced(data['id'] as String);
        debugPrint('Synced customer: ${data['name']}');
      } catch (e) {
        debugPrint('Failed to sync customer: $e');
      }
    }
  }

  /// Push unsynced transactions to Supabase
  Future<void> _syncTransactions() async {
    final unsyncedTransactions =
        await DatabaseHelper.getUnsyncedTransactions();

    for (final txMap in unsyncedTransactions) {
      try {
        final data = Map<String, dynamic>.from(txMap);
        data.remove('is_synced');
        data.remove('customer_name');

        await _supabase.from('transactions').upsert(data);
        await DatabaseHelper.markTransactionSynced(data['id'] as String);
        debugPrint('Synced transaction: ${data['id']}');
      } catch (e) {
        debugPrint('Failed to sync transaction: $e');
      }
    }
  }

  /// Pull remote data and merge into local DB
  Future<void> _pullRemoteData(String userId) async {
    try {
      // Pull customers
      final remoteCustomers = await _supabase
          .from('customers')
          .select()
          .eq('user_id', userId)
          .order('updated_at', ascending: false);

      if (remoteCustomers.isNotEmpty) {
        await DatabaseHelper.bulkInsertCustomers(
          remoteCustomers.cast<Map<String, dynamic>>(),
        );
      }

      // Pull transactions
      final remoteTransactions = await _supabase
          .from('transactions')
          .select()
          .eq('user_id', userId)
          .order('date', ascending: false);

      if (remoteTransactions.isNotEmpty) {
        await DatabaseHelper.bulkInsertTransactions(
          remoteTransactions.cast<Map<String, dynamic>>(),
        );
      }

      debugPrint(
          'Pulled ${remoteCustomers.length} customers, ${remoteTransactions.length} transactions');
    } catch (e) {
      debugPrint('Pull remote data error: $e');
    }
  }
}
