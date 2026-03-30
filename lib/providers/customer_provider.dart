import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/customer.dart';
import '../services/customer_service.dart';

final customerListProvider =
    AsyncNotifierProvider<CustomerListNotifier, List<Customer>>(
        CustomerListNotifier.new);

class CustomerListNotifier extends AsyncNotifier<List<Customer>> {
  @override
  Future<List<Customer>> build() async {
    return await CustomerService.getCustomers();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = AsyncData(await CustomerService.getCustomers());
  }

  Future<Customer> addCustomer({
    required String name,
    String? phone,
    String? address,
    String? city,
  }) async {
    final customer = await CustomerService.addCustomer(
      name: name,
      phone: phone,
      address: address,
      city: city,
    );
    await refresh();
    return customer;
  }

  Future<void> updateCustomer(Customer customer) async {
    await CustomerService.updateCustomer(customer);
    await refresh();
  }

  Future<void> deleteCustomer(String id) async {
    await CustomerService.deleteCustomer(id);
    await refresh();
  }
}

final customerBalanceProvider =
    FutureProvider.family<Map<String, double>, String>((ref, customerId) async {
  return await CustomerService.getCustomerBalance(customerId);
});

final customerSearchProvider =
    FutureProvider.family<List<Customer>, String>((ref, query) async {
  if (query.isEmpty) return await CustomerService.getCustomers();
  return await CustomerService.searchCustomers(query);
});
