import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../config/app_theme.dart';
import '../models/transaction.dart';
import '../providers/transaction_provider.dart';
import '../providers/customer_provider.dart';
import '../services/customer_service.dart';
import '../models/customer.dart';

class TransactionDetailScreen extends ConsumerStatefulWidget {
  final String transactionId;

  const TransactionDetailScreen({
    super.key,
    required this.transactionId,
  });

  @override
  ConsumerState<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState
    extends ConsumerState<TransactionDetailScreen> {
  Transaction? _transaction;
  Customer? _customer;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final transactions = ref.read(transactionListProvider).valueOrNull ?? [];
    _transaction =
        transactions.where((t) => t.id == widget.transactionId).firstOrNull;

    if (_transaction != null) {
      _customer = await CustomerService.getCustomer(_transaction!.customerId);
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_transaction == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Entry Details')),
        body: const Center(child: Text('Transaction not found')),
      );
    }

    final tx = _transaction!;
    final isAdvance = tx.isAdvance;
    final color = isAdvance ? AppTheme.advance : AppTheme.debt;
    final currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Entry Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => context.push(
                '/add-entry?transactionId=${tx.id}&customerId=${tx.customerId}'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ============ AMOUNT CARD ============
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isAdvance
                    ? [const Color(0xFF1B5E20), const Color(0xFF2E7D32)]
                    : [const Color(0xFFB71C1C), const Color(0xFFC62828)],
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isAdvance
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isAdvance ? 'ADVANCE' : 'DEBT',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  currencyFormat.format(tx.amount),
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  DateFormat('EEEE, dd MMMM yyyy • hh:mm a').format(tx.date),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                      ),
                ),
                if (!tx.isSynced) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.cloud_off_rounded,
                            color: Colors.white, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Not synced',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ============ CUSTOMER INFO ============
          _SectionHeader(title: 'Customer'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _InfoRow(
                  icon: Icons.person_rounded,
                  label: 'Name',
                  value: _customer?.name ?? tx.customerName ?? '—',
                ),
                if (_customer?.phone != null &&
                    _customer!.phone!.isNotEmpty) ...[
                  const Divider(height: 20),
                  _InfoRow(
                    icon: Icons.phone_rounded,
                    label: 'Phone',
                    value: _customer!.phone!,
                  ),
                ],
                if (_customer?.address != null &&
                    _customer!.address!.isNotEmpty) ...[
                  const Divider(height: 20),
                  _InfoRow(
                    icon: Icons.home_rounded,
                    label: 'Address',
                    value: _customer!.address!,
                  ),
                ],
                if (_customer?.city != null &&
                    _customer!.city!.isNotEmpty) ...[
                  const Divider(height: 20),
                  _InfoRow(
                    icon: Icons.location_on_rounded,
                    label: 'City / Village',
                    value: _customer!.city!,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ============ NOTE ============
          if (tx.note != null && tx.note!.isNotEmpty) ...[
            _SectionHeader(title: 'Note'),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.sticky_note_2_rounded,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      tx.note!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],

          // ============ INVOICE ============
          _SectionHeader(title: 'Invoice'),
          const SizedBox(height: 8),
          if (tx.invoiceUrl != null && tx.invoiceUrl!.isNotEmpty)
            _InvoiceViewer(invoiceUrl: tx.invoiceUrl!)
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(Icons.receipt_long_rounded,
                      size: 40,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurfaceVariant
                          .withValues(alpha: 0.4)),
                  const SizedBox(height: 12),
                  Text(
                    'No invoice attached',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => context.push(
                        '/add-entry?transactionId=${tx.id}&customerId=${tx.customerId}'),
                    icon: const Icon(Icons.add_photo_alternate_rounded,
                        size: 18),
                    label: const Text('Add Invoice'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),

          // ============ META INFO ============
          _SectionHeader(title: 'Details'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                _InfoRow(
                  icon: Icons.calendar_today_rounded,
                  label: 'Date',
                  value:
                      DateFormat('dd MMM yyyy, hh:mm a').format(tx.date),
                ),
                const Divider(height: 20),
                _InfoRow(
                  icon: Icons.access_time_rounded,
                  label: 'Created',
                  value: DateFormat('dd MMM yyyy, hh:mm a')
                      .format(tx.createdAt),
                ),
                const Divider(height: 20),
                _InfoRow(
                  icon: Icons.fingerprint_rounded,
                  label: 'ID',
                  value: tx.id.substring(0, 8).toUpperCase(),
                ),
                const Divider(height: 20),
                _InfoRow(
                  icon: Icons.cloud_rounded,
                  label: 'Sync Status',
                  value: tx.isSynced ? 'Synced ✓' : 'Pending sync',
                  valueColor: tx.isSynced ? AppTheme.advance : Colors.orange,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // ============ VIEW CUSTOMER BUTTON ============
          if (_customer != null)
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () =>
                    context.push('/customer/${_customer!.id}'),
                icon: const Icon(Icons.person_rounded, size: 18),
                label: Text('View ${_customer!.name}\'s profile'),
              ),
            ),
          const SizedBox(height: 60),
        ],
      ),
    );
  }
}

// ============ SUB WIDGETS ============

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon,
            size: 18,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 10),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _InvoiceViewer extends StatefulWidget {
  final String invoiceUrl;
  const _InvoiceViewer({required this.invoiceUrl});

  @override
  State<_InvoiceViewer> createState() => _InvoiceViewerState();
}

class _InvoiceViewerState extends State<_InvoiceViewer> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        children: [
          // Thumbnail / Expanded image
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(16),
                bottom:
                    _expanded ? Radius.zero : const Radius.circular(16),
              ),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
                height: _expanded ? null : 200,
                constraints: _expanded
                    ? BoxConstraints(
                        maxHeight:
                            MediaQuery.of(context).size.height * 0.6,
                      )
                    : null,
                width: double.infinity,
                child: Image.network(
                  widget.invoiceUrl,
                  fit: _expanded ? BoxFit.contain : BoxFit.cover,
                  loadingBuilder: (_, child, progress) {
                    if (progress == null) return child;
                    return SizedBox(
                      height: 200,
                      child: Center(
                        child: CircularProgressIndicator(
                          value: progress.expectedTotalBytes != null
                              ? progress.cumulativeBytesLoaded /
                                  progress.expectedTotalBytes!
                              : null,
                        ),
                      ),
                    );
                  },
                  errorBuilder: (_, __, ___) => SizedBox(
                    height: 200,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.broken_image_rounded,
                              size: 40,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                          const SizedBox(height: 8),
                          Text(
                            'Could not load invoice',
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
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Action bar
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Icon(
                  Icons.receipt_rounded,
                  size: 16,
                  color: AppTheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Invoice attached',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _expanded = !_expanded),
                  icon: Icon(
                    _expanded
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                    size: 18,
                  ),
                  label: Text(_expanded ? 'Collapse' : 'Expand'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
