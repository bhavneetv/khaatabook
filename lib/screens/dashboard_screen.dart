import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../config/app_theme.dart';
import '../providers/transaction_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/connectivity_provider.dart';
import '../services/haptic_service.dart';
import '../services/sync_service.dart';
import '../widgets/balance_card.dart';
import '../widgets/transaction_card.dart';
import '../widgets/customer_tile.dart';
import '../widgets/empty_state.dart';
import '../widgets/offline_banner.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balanceAsync = ref.watch(balanceSummaryProvider);
    final transactionsAsync = ref.watch(transactionListProvider);
    final customersAsync = ref.watch(customerListProvider);
    final weeklyAsync = ref.watch(weeklyChartDataProvider);
    final isOnline = ref.watch(isOnlineProvider);

    final unsyncedTxCount = transactionsAsync.whenOrNull(
        data: (txs) => txs.where((t) => !t.isSynced).length,
      ) ??
      0;
    final unsyncedCustomerCount = customersAsync.whenOrNull(
        data: (customers) =>
          customers.where((c) => !c.isSynced).length,
      ) ??
      0;
    final pendingSyncCount = unsyncedTxCount + unsyncedCustomerCount;

    return RefreshIndicator(
      onRefresh: () async {
        await HapticService.medium();
        ref.invalidate(transactionListProvider);
        ref.invalidate(customerListProvider);
        ref.invalidate(balanceSummaryProvider);
        ref.invalidate(weeklyChartDataProvider);
      },
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (!isOnline) const OfflineBanner(),
          const SizedBox(height: 16),

          if (pendingSyncCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: FilledButton.icon(
                onPressed: () async {
                  if (!isOnline) {
                    await HapticService.offlineAlert();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                            Text('You are offline. Connect to sync data.'),
                      ),
                    );
                    return;
                  }

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Syncing $pendingSyncCount pending item(s)...',
                      ),
                    ),
                  );

                  await SyncService().syncAll();
                  ref.invalidate(transactionListProvider);
                  ref.invalidate(customerListProvider);
                  ref.invalidate(balanceSummaryProvider);
                  ref.invalidate(weeklyChartDataProvider);

                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Sync completed'),
                      backgroundColor: AppTheme.advance,
                    ),
                  );
                },
                icon: const Icon(Icons.sync_rounded),
                label: Text('Sync Pending Data ($pendingSyncCount)'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.amber.shade700,
                  foregroundColor: Colors.black,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          if (pendingSyncCount > 0) const SizedBox(height: 14),

          // Greeting
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              _getGreeting(),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now()),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          const SizedBox(height: 20),

          // Balance Card
          balanceAsync.when(
            data: (balance) => BalanceCard(
              totalAdvance: balance['advance'] ?? 0,
              totalDebt: balance['debt'] ?? 0,
              netBalance: balance['net'] ?? 0,
            ),
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
            error: (e, _) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),

          // Weekly Chart
          weeklyAsync.when(
            data: (data) {
              if (data.every(
                  (d) => d['advance'] == 0.0 && d['debt'] == 0.0)) {
                return const SizedBox.shrink();
              }
              return _buildChart(context, data);
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),

          // Recent Transactions
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Transactions',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
            ),
          ),

          transactionsAsync.when(
            data: (transactions) {
              if (transactions.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: 'No transactions yet',
                  subtitle: 'Tap + to add your first entry',
                );
              }
              final recent = transactions.take(5).toList();
              return Column(
                children: recent
                    .map((tx) => TransactionCard(
                          transaction: tx,
                          onTap: () => context.push(
                              '/add-entry?transactionId=${tx.id}&customerId=${tx.customerId}'),
                        ))
                    .toList(),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),

          // Top Customers
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(
              'Your Customers',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),

          customersAsync.when(
            data: (customers) {
              if (customers.isEmpty) {
                return const EmptyState(
                  icon: Icons.people_outline_rounded,
                  title: 'No customers yet',
                  subtitle: 'Add a transaction to create your first customer',
                );
              }
              final top = customers.take(5).toList();
              return Column(
                children: top
                    .map((c) => CustomerTile(
                          customer: c,
                          onTap: () => context.push('/customer/${c.id}'),
                        ))
                    .toList(),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),

          const SizedBox(height: 100),
        ],
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  Widget _buildChart(
      BuildContext context, List<Map<String, dynamic>> data) {
    final dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = DateTime.now();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This Week',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: data
                        .map((d) => (d['advance'] as double) >
                                (d['debt'] as double)
                            ? d['advance'] as double
                            : d['debt'] as double)
                        .fold<double>(0, (a, b) => a > b ? a : b) *
                    1.2,
                barTouchData: BarTouchData(enabled: false),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, _) {
                        final idx =
                            (now.weekday - 7 + value.toInt()) % 7;
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            dayLabels[idx],
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: data.asMap().entries.map((entry) {
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: entry.value['advance'] as double,
                        color: AppTheme.advance,
                        width: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      BarChartRodData(
                        toY: entry.value['debt'] as double,
                        color: AppTheme.debt,
                        width: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ChartLegend(color: AppTheme.advance, label: 'Advance'),
              const SizedBox(width: 20),
              _ChartLegend(color: AppTheme.debt, label: 'Debt'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChartLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _ChartLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}
