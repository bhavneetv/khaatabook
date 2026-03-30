import 'package:uuid/uuid.dart';
import '../models/customer.dart';
import 'database_helper.dart';
import 'connectivity_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CustomerService {
  static final _supabase = Supabase.instance.client;
  static final _connectivity = ConnectivityService();
  static const _uuid = Uuid();

  /// Add a new customer — saves locally, then syncs if online
  static Future<Customer> addCustomer({
    required String name,
    String? phone,
    String? address,
    String? city,
  }) async {
    final userId = _supabase.auth.currentUser!.id;
    final now = DateTime.now();
    final customer = Customer(
      id: _uuid.v4(),
      userId: userId,
      name: name,
      phone: phone,
      address: address,
      city: city,
      createdAt: now,
      updatedAt: now,
      isSynced: false,
    );

    // Save locally first
    await DatabaseHelper.insertCustomer(customer.toLocalJson());

    // Try to sync remotely
    if (_connectivity.isOnline) {
      try {
        await _supabase.from('customers').upsert(customer.toJson());
        await DatabaseHelper.markCustomerSynced(customer.id);
        return customer.copyWith(isSynced: true);
      } catch (_) {
        // Stay unsynced, will sync later
      }
    }

    return customer;
  }

  /// Update a customer
  static Future<Customer> updateCustomer(Customer customer) async {
    final updated =
        customer.copyWith(updatedAt: DateTime.now(), isSynced: false);

    await DatabaseHelper.updateCustomer(updated.toLocalJson());

    if (_connectivity.isOnline) {
      try {
        await _supabase.from('customers').upsert(updated.toJson());
        await DatabaseHelper.markCustomerSynced(updated.id);
        return updated.copyWith(isSynced: true);
      } catch (_) {}
    }

    return updated;
  }

  /// Delete a customer
  static Future<void> deleteCustomer(String id) async {
    await DatabaseHelper.deleteCustomer(id);

    if (_connectivity.isOnline) {
      try {
        await _supabase.from('customers').delete().eq('id', id);
      } catch (_) {}
    }
  }

  /// Get all customers for current user (from local DB)
  static Future<List<Customer>> getCustomers() async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return [];

    final results = await DatabaseHelper.getCustomers(userId);
    return results.map((e) => Customer.fromLocalJson(e)).toList();
  }

  /// Get a single customer
  static Future<Customer?> getCustomer(String id) async {
    final result = await DatabaseHelper.getCustomer(id);
    return result != null ? Customer.fromLocalJson(result) : null;
  }

  /// Search customers by name
  static Future<List<Customer>> searchCustomers(String query) async {
    final all = await getCustomers();
    return all
        .where(
            (c) => c.name.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  /// Get customer balance summary
  static Future<Map<String, double>> getCustomerBalance(
      String customerId) async {
    return await DatabaseHelper.getCustomerBalance(customerId);
  }
}
