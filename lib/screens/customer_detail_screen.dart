import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import '../config/app_theme.dart';
import '../providers/customer_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/transaction_card.dart';
import '../widgets/empty_state.dart';

class CustomerDetailScreen extends ConsumerWidget {
  final String customerId;

  const CustomerDetailScreen({
    super.key,
    required this.customerId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(customerBalanceProvider(customerId));
    final transactionsAsync =
        ref.watch(customerTransactionsProvider(customerId));
    final customersAsync = ref.watch(customerListProvider);
    final currencyFormat =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    final customer = customersAsync.whenOrNull(
      data: (list) => list.where((c) => c.id == customerId).firstOrNull,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(customer?.name ?? 'Customer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: () => _shareCustomerDetails(
                context, ref, customer?.name ?? ''),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded),
            onPressed: () => _deleteCustomer(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            context.push('/add-entry?customerId=$customerId'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Entry'),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Customer info header
          if (customer != null)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color:
                    Theme.of(context).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  // Avatar
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppTheme.primaryDark, AppTheme.primary],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Center(
                      child: Text(
                        customer.name.isNotEmpty
                            ? customer.name[0].toUpperCase()
                            : '?',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    customer.name,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (customer.phone != null &&
                      customer.phone!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      customer.phone!,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                    ),
                  ],
                  if (customer.city != null &&
                      customer.city!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_on_outlined,
                            size: 14,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant),
                        const SizedBox(width: 2),
                        Text(
                          '${customer.address ?? ''} ${customer.city!}'
                              .trim(),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

          // Balance
          balanceAsync.when(
            data: (balance) {
              final net = balance['net'] ?? 0;
              final isPositive = net >= 0;

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: 'Received',
                        amount: currencyFormat
                            .format(balance['advance'] ?? 0),
                        color: AppTheme.advance,
                        icon: Icons.arrow_downward_rounded,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        label: 'Given',
                        amount: currencyFormat
                            .format(balance['debt'] ?? 0),
                        color: AppTheme.debt,
                        icon: Icons.arrow_upward_rounded,
                      ),
                    ),
                  ],
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 8),

          balanceAsync.when(
            data: (balance) {
              final net = balance['net'] ?? 0;
              final isPositive = net >= 0;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: (isPositive ? AppTheme.advance : AppTheme.debt)
                        .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Net: ',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                      Text(
                        '${isPositive ? '+' : '-'} ${currencyFormat.format(net.abs())}',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(
                              color: isPositive
                                  ? AppTheme.advance
                                  : AppTheme.debt,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),

          const SizedBox(height: 24),

          // Transaction History
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Transaction History',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          const SizedBox(height: 8),

          transactionsAsync.when(
            data: (transactions) {
              if (transactions.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'No transactions',
                  subtitle: 'Add the first entry for this customer',
                );
              }
              return Column(
                children: transactions
                    .map((tx) => TransactionCard(
                          transaction: tx,
                          onTap: () => context.push(
                              '/transaction/${tx.id}'),
                        ))
                    .toList(),
              );
            },
            loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),
          const SizedBox(height: 100),
        ],
      ),
    );
  }

  void _shareCustomerDetails(
      BuildContext context, WidgetRef ref, String name) async {
    final balance = await ref.read(customerBalanceProvider(customerId).future);
    final transactions =
        await ref.read(customerTransactionsProvider(customerId).future);

    final buffer = StringBuffer();
    buffer.writeln('📒 SmartKhaata - Customer Report');
    buffer.writeln('Customer: $name');
    buffer.writeln(
        'Total Received: ₹${(balance['advance'] ?? 0).toStringAsFixed(2)}');
    buffer.writeln(
        'Total Given: ₹${(balance['debt'] ?? 0).toStringAsFixed(2)}');
    buffer.writeln(
        'Net Balance: ₹${(balance['net'] ?? 0).toStringAsFixed(2)}');
    buffer.writeln('\nRecent Transactions:');

    for (final tx in transactions.take(10)) {
      final type = tx.isAdvance ? '↓ Advance' : '↑ Debt';
      buffer.writeln(
          '  $type ₹${tx.amount.toStringAsFixed(2)} - ${DateFormat('dd/MM/yy').format(tx.date)}');
    }

    await Share.share(buffer.toString());
  }

  void _deleteCustomer(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Customer'),
        content: const Text(
            'This will delete the customer and all their transactions. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: AppTheme.debt)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref
          .read(customerListProvider.notifier)
          .deleteCustomer(customerId);
      if (context.mounted) context.pop();
    }
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String amount;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}
