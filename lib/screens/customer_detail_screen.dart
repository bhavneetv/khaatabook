import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_theme.dart';
import '../models/customer.dart';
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
    final profileCaptureKey = GlobalKey();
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
            onPressed: customer == null
                ? null
                : () => _shareCustomerDetails(
                      context,
                      ref,
                      customer,
                      profileCaptureKey,
                    ),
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
        icon: const Icon(Icons.note_add_rounded,
            color: Colors.white, size: 22),
        label: const Text('Add Entry'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Customer profile section (capturable for WhatsApp sharing)
          if (customer != null)
            RepaintBoundary(
              key: profileCaptureKey,
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerLowest,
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
                              colors: [
                                AppTheme.primaryDark,
                                AppTheme.primary,
                              ],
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
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        _ContactInfoRow(
                          icon: Icons.phone_rounded,
                          value: customer.phone?.isNotEmpty == true
                              ? customer.phone!
                              : 'No phone number',
                        ),
                        const SizedBox(height: 8),
                        _ContactInfoRow(
                          icon: Icons.location_on_outlined,
                          value: _formatAddress(customer),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: customer.phone?.trim().isNotEmpty ==
                                        true
                                    ? () => _callCustomer(
                                          context,
                                          customer.phone!,
                                        )
                                    : null,
                                icon: const Icon(Icons.call_rounded, size: 18),
                                label: const Text('Call'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _shareCustomerDetails(
                                  context,
                                  ref,
                                  customer,
                                  profileCaptureKey,
                                  preferWhatsApp: true,
                                ),
                                icon: const Icon(
                                  Icons.chat_rounded,
                                  size: 18,
                                  color: AppTheme.advance,
                                ),
                                label: const Text('WhatsApp'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.advance,
                                  side: const BorderSide(
                                    color: AppTheme.advance,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Balance
                  balanceAsync.when(
                    data: (balance) {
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
                            color: (isPositive
                                    ? AppTheme.advance
                                    : AppTheme.debt)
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
                  const SizedBox(height: 10),

                  balanceAsync.when(
                    data: (balance) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _CustomerBalanceBarGraph(
                        totalAdvance:
                            (balance['advance'] ?? 0).toDouble(),
                        totalDebt: (balance['debt'] ?? 0).toDouble(),
                      ),
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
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

  Future<void> _shareCustomerDetails(
    BuildContext context,
    WidgetRef ref,
    Customer customer,
    GlobalKey profileCaptureKey, {
    bool preferWhatsApp = false,
  }) async {
    final balance = await ref.read(customerBalanceProvider(customerId).future);
    final transactions =
        await ref.read(customerTransactionsProvider(customerId).future);

    final text = _buildCustomerShareText(customer, balance, transactions);
    final imageBytes = await _capturePng(profileCaptureKey);

    if (imageBytes != null) {
      final tempDir = await getTemporaryDirectory();
      final file = File(
        '${tempDir.path}/customer_profile_${customer.id}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(imageBytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: text,
        subject: 'Customer Profile - ${customer.name}',
      );
    } else {
      await Share.share(text);
    }

    if (!preferWhatsApp) return;

    final waPhone = _normalizeWhatsAppPhone(customer.phone);
    if (waPhone == null) return;
    final waUri = Uri.parse(
      'https://wa.me/$waPhone?text=${Uri.encodeComponent(text)}',
    );
    await launchUrl(waUri, mode: LaunchMode.externalApplication);
  }

  String _buildCustomerShareText(
    Customer customer,
    Map<String, double> balance,
    List transactions,
  ) {
    final buffer = StringBuffer();
    buffer.writeln('📒 Smart Khaata - Customer Report');
    buffer.writeln('Customer: ${customer.name}');
    if (customer.phone?.isNotEmpty == true) {
      buffer.writeln('Phone: ${customer.phone}');
    }
    buffer.writeln('Address: ${_formatAddress(customer)}');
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

    return buffer.toString();
  }

  Future<Uint8List?> _capturePng(GlobalKey boundaryKey) async {
    final context = boundaryKey.currentContext;
    if (context == null) return null;

    final boundary = context.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final image = await boundary.toImage(pixelRatio: 2.5);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<void> _callCustomer(BuildContext context, String phone) async {
    final sanitized = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (sanitized.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid phone number')),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: sanitized);
    final launched = await launchUrl(uri);
    if (launched || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open phone app')),
    );
  }

  String? _normalizeWhatsAppPhone(String? phone) {
    if (phone == null || phone.trim().isEmpty) return null;
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return null;
    if (digits.length == 10) return '91$digits';
    return digits;
  }

  String _formatAddress(Customer customer) {
    final address = customer.address?.trim() ?? '';
    final city = customer.city?.trim() ?? '';
    if (address.isEmpty && city.isEmpty) return 'Address not added';
    if (address.isEmpty) return city;
    if (city.isEmpty) return address;
    return '$address, $city';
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

class _ContactInfoRow extends StatelessWidget {
  final IconData icon;
  final String value;

  const _ContactInfoRow({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
      ],
    );
  }
}

class _CustomerBalanceBarGraph extends StatelessWidget {
  final double totalAdvance;
  final double totalDebt;

  const _CustomerBalanceBarGraph({
    required this.totalAdvance,
    required this.totalDebt,
  });

  @override
  Widget build(BuildContext context) {
    final maxValue = totalAdvance > totalDebt ? totalAdvance : totalDebt;
    final maxY = maxValue <= 0 ? 10.0 : maxValue * 1.25;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Balance Graph',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 140,
            child: BarChart(
              BarChartData(
                maxY: maxY,
                alignment: BarChartAlignment.spaceAround,
                barTouchData: BarTouchData(enabled: false),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final label = value.toInt() == 0 ? 'Advance' : 'Debt';
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            label,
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
                ),
                barGroups: [
                  BarChartGroupData(
                    x: 0,
                    barRods: [
                      BarChartRodData(
                        toY: totalAdvance,
                        width: 24,
                        color: AppTheme.advance,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ),
                  BarChartGroupData(
                    x: 1,
                    barRods: [
                      BarChartRodData(
                        toY: totalDebt,
                        width: 24,
                        color: AppTheme.debt,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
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
