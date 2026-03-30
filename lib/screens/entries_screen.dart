import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_theme.dart';
import '../providers/transaction_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/connectivity_provider.dart';
import '../services/haptic_service.dart';
import '../widgets/transaction_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/offline_banner.dart';
import '../models/transaction.dart';
import '../models/customer.dart';

class EntriesScreen extends ConsumerStatefulWidget {
  const EntriesScreen({super.key});

  @override
  ConsumerState<EntriesScreen> createState() => _EntriesScreenState();
}

class _EntriesScreenState extends ConsumerState<EntriesScreen> {
  static const String _prefsSearchQueryKey = 'entries.search_query';
  static const String _prefsTypeFilterKey = 'entries.type_filter';
  static const String _prefsDateStartKey = 'entries.date_start_ms';
  static const String _prefsDateEndKey = 'entries.date_end_ms';
  static const String _prefsCityFilterKey = 'entries.city_filter';
  static const String _prefsGroupByKey = 'entries.group_by_customer';
  static const String _prefsCollapseAllKey = 'entries.collapse_all_groups';

  String _searchQuery = '';
  String? _typeFilter;
  DateTimeRange? _dateRange;
  String? _cityFilter;
  final _searchController = TextEditingController();

  bool _showAdvancedFilters = false;
  bool _groupByCustomer = false;
  bool _collapseAllGroups = false;
  final Map<String, bool> _groupExpandedState = {};

  @override
  void initState() {
    super.initState();
    _restoreSavedFilters();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearAllFilters() {
    setState(() {
      _searchQuery = '';
      _typeFilter = null;
      _dateRange = null;
      _cityFilter = null;
      _groupByCustomer = false;
      _collapseAllGroups = false;
      _groupExpandedState.clear();
      _searchController.clear();
      _showAdvancedFilters = false;
    });
    unawaited(_saveFilters());
  }

  bool get _hasActiveFilters =>
      _typeFilter != null || _dateRange != null || _cityFilter != null || _groupByCustomer;

  void _setFilterState(VoidCallback updater) {
    setState(updater);
    unawaited(_saveFilters());
  }

  Future<void> _restoreSavedFilters() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSearch = prefs.getString(_prefsSearchQueryKey) ?? '';
    final savedType = prefs.getString(_prefsTypeFilterKey);
    final savedDateStart = prefs.getInt(_prefsDateStartKey);
    final savedDateEnd = prefs.getInt(_prefsDateEndKey);
    final savedCity = prefs.getString(_prefsCityFilterKey);
    final savedGroupBy = prefs.getBool(_prefsGroupByKey) ?? false;
    final savedCollapseAll = prefs.getBool(_prefsCollapseAllKey) ?? false;

    DateTimeRange? restoredRange;
    if (savedDateStart != null && savedDateEnd != null) {
      final start = DateTime.fromMillisecondsSinceEpoch(savedDateStart);
      final end = DateTime.fromMillisecondsSinceEpoch(savedDateEnd);
      if (!end.isBefore(start)) {
        restoredRange = DateTimeRange(start: start, end: end);
      }
    }

    if (!mounted) return;
    setState(() {
      _searchQuery = savedSearch;
      _typeFilter = savedType;
      _dateRange = restoredRange;
      _cityFilter = savedCity;
      _groupByCustomer = savedGroupBy;
      _collapseAllGroups = savedGroupBy ? savedCollapseAll : false;
      _groupExpandedState.clear();
      _searchController.text = savedSearch;
    });
  }

  Future<void> _saveFilters() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_prefsSearchQueryKey, _searchQuery);

    if (_typeFilter == null) {
      await prefs.remove(_prefsTypeFilterKey);
    } else {
      await prefs.setString(_prefsTypeFilterKey, _typeFilter!);
    }

    if (_dateRange == null) {
      await prefs.remove(_prefsDateStartKey);
      await prefs.remove(_prefsDateEndKey);
    } else {
      await prefs.setInt(
          _prefsDateStartKey, _dateRange!.start.millisecondsSinceEpoch);
      await prefs.setInt(
          _prefsDateEndKey, _dateRange!.end.millisecondsSinceEpoch);
    }

    if (_cityFilter == null || _cityFilter!.isEmpty) {
      await prefs.remove(_prefsCityFilterKey);
    } else {
      await prefs.setString(_prefsCityFilterKey, _cityFilter!);
    }

    await prefs.setBool(_prefsGroupByKey, _groupByCustomer);
    await prefs.setBool(_prefsCollapseAllKey, _collapseAllGroups);
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 1)),
      initialDateRange: _dateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 30)),
            end: now,
          ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppTheme.primary,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      _setFilterState(() => _dateRange = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final transactionsAsync = ref.watch(transactionListProvider);
    final customersAsync = ref.watch(customerListProvider);
    final isOnline = ref.watch(isOnlineProvider);

    // Build list of unique cities from customers
    final cities = customersAsync.whenOrNull(
          data: (customers) => customers
              .where((c) => c.city != null && c.city!.isNotEmpty)
              .map((c) => c.city!)
              .toSet()
              .toList()
            ..sort(),
        ) ??
        [];

    // Build customer lookup map for address/city search
    final customerMap = customersAsync.whenOrNull(
          data: (customers) => {
            for (final c in customers) c.id: c,
          },
        ) ??
        {};

    return Column(
      children: [
        if (!isOnline) const OfflineBanner(),

        // ============ SEARCH BAR ============
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: TextField(
            controller: _searchController,
            onChanged: (v) => _setFilterState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search by name, address, city, amount...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Filter toggle
                  IconButton(
                    icon: Icon(
                      Icons.tune_rounded,
                      color: _hasActiveFilters
                          ? AppTheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () {
                      setState(
                          () => _showAdvancedFilters = !_showAdvancedFilters);
                    },
                  ),
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        _setFilterState(() => _searchQuery = '');
                      },
                    ),
                ],
              ),
            ),
          ),
        ),

        // ============ TYPE FILTER CHIPS ============
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChip(
                  label: 'All',
                  selected: _typeFilter == null,
                  onTap: () => _setFilterState(() => _typeFilter = null),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Advance',
                  selected: _typeFilter == 'advance',
                  onTap: () =>
                      _setFilterState(() => _typeFilter = 'advance'),
                  activeColor: AppTheme.advance,
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Debt',
                  selected: _typeFilter == 'debt',
                  onTap: () => _setFilterState(() => _typeFilter = 'debt'),
                  activeColor: AppTheme.debt,
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Group by',
                  selected: _groupByCustomer,
                  onTap: () {
                    _setFilterState(() {
                      final enablingGroupBy = !_groupByCustomer;
                      _groupByCustomer = enablingGroupBy;
                      _collapseAllGroups = enablingGroupBy;
                      _groupExpandedState.clear();
                    });
                  },
                ),
                if (_groupByCustomer) ...[
                  const SizedBox(width: 8),
                  _FilterChip(
                    label: _collapseAllGroups ? 'Expand all' : 'Collapse all',
                    selected: _collapseAllGroups,
                    onTap: () {
                      _setFilterState(() {
                        _collapseAllGroups = !_collapseAllGroups;
                        _groupExpandedState.clear();
                      });
                    },
                  ),
                ],
                if (_hasActiveFilters) ...[
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _clearAllFilters,
                    child: const Text('Clear all'),
                  ),
                ],
              ],
            ),
          ),
        ),

        // ============ ADVANCED FILTERS PANEL ============
        if (_showAdvancedFilters)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Theme.of(context)
                    .colorScheme
                    .outlineVariant
                    .withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Advanced Filters',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),

                // Date Range
                InkWell(
                  onTap: _pickDateRange,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.date_range_rounded,
                            size: 20,
                            color: _dateRange != null
                                ? AppTheme.primary
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _dateRange != null
                                ? '${DateFormat('dd MMM yy').format(_dateRange!.start)} — ${DateFormat('dd MMM yy').format(_dateRange!.end)}'
                                : 'Filter by date range',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: _dateRange != null
                                      ? null
                                      : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                ),
                          ),
                        ),
                        if (_dateRange != null)
                          GestureDetector(
                          onTap: () => _setFilterState(() => _dateRange = null),
                            child: Icon(Icons.close_rounded,
                                size: 18,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // City filter dropdown
                if (cities.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _cityFilter,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'City / Village',
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHigh,
                      prefixIcon: Icon(Icons.location_on_outlined,
                          size: 20,
                          color: _cityFilter != null
                              ? AppTheme.primary
                              : Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All cities'),
                      ),
                      ...cities.map((city) => DropdownMenuItem(
                            value: city,
                            child: Text(city),
                          )),
                    ],
                    onChanged: (v) => _setFilterState(() => _cityFilter = v),
                  ),
                const SizedBox(height: 4),
              ],
            ),
          ),

        // ============ ACTIVE FILTER PILLS ============
        if (_hasActiveFilters && !_showAdvancedFilters)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (_dateRange != null)
                    _ActiveFilterPill(
                      label:
                          '${DateFormat('dd/MM').format(_dateRange!.start)} - ${DateFormat('dd/MM').format(_dateRange!.end)}',
                      icon: Icons.date_range_rounded,
                      onRemove: () => _setFilterState(() => _dateRange = null),
                    ),
                  if (_cityFilter != null) ...[
                    if (_dateRange != null) const SizedBox(width: 8),
                    _ActiveFilterPill(
                      label: _cityFilter!,
                      icon: Icons.location_on_outlined,
                      onRemove: () => _setFilterState(() => _cityFilter = null),
                    ),
                  ],
                  if (_groupByCustomer) ...[
                    if (_dateRange != null || _cityFilter != null)
                      const SizedBox(width: 8),
                    _ActiveFilterPill(
                      label: 'Grouped',
                      icon: Icons.people_alt_rounded,
                      onRemove: () {
                        _setFilterState(() {
                          _groupByCustomer = false;
                          _collapseAllGroups = false;
                          _groupExpandedState.clear();
                        });
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),

        // ============ TRANSACTIONS LIST ============
        Expanded(
          child: transactionsAsync.when(
            data: (transactions) {
              var filtered = transactions;

              // Type filter
              if (_typeFilter != null) {
                filtered = filtered
                    .where((t) => t.type == _typeFilter)
                    .toList();
              }

              // Date range filter
              if (_dateRange != null) {
                filtered = filtered.where((t) {
                  return !t.date.isBefore(_dateRange!.start) &&
                      t.date.isBefore(
                          _dateRange!.end.add(const Duration(days: 1)));
                }).toList();
              }

              // City filter — need to match customer's city
              if (_cityFilter != null) {
                filtered = filtered.where((t) {
                  final customer = customerMap[t.customerId];
                  return customer?.city?.toLowerCase() ==
                      _cityFilter!.toLowerCase();
                }).toList();
              }

              // Text search — match name, address, city, note, amount, date
              if (_searchQuery.isNotEmpty) {
                final q = _searchQuery.toLowerCase();
                filtered = filtered.where((t) {
                  // Name match
                  if (t.customerName?.toLowerCase().contains(q) ?? false) {
                    return true;
                  }
                  // Note match
                  if (t.note?.toLowerCase().contains(q) ?? false) {
                    return true;
                  }
                  // Amount match
                  if (t.amount.toStringAsFixed(0).contains(q) ||
                      t.amount.toStringAsFixed(2).contains(q)) {
                    return true;
                  }
                  // Date match (e.g. "March", "15 Mar", "2026")
                  final dateStr =
                      DateFormat('dd MMMM yyyy').format(t.date).toLowerCase();
                  if (dateStr.contains(q)) return true;

                  // Customer address/city match
                  final customer = customerMap[t.customerId];
                  if (customer != null) {
                    if (customer.address?.toLowerCase().contains(q) ?? false) {
                      return true;
                    }
                    if (customer.city?.toLowerCase().contains(q) ?? false) {
                      return true;
                    }
                    if (customer.phone?.contains(q) ?? false) return true;
                  }

                  return false;
                }).toList();
              }

              if (filtered.isEmpty) {
                return EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: _hasActiveFilters || _searchQuery.isNotEmpty
                      ? 'No entries found'
                      : 'No entries yet',
                  subtitle: _hasActiveFilters || _searchQuery.isNotEmpty
                      ? 'Try adjusting your search or filters'
                      : 'Tap + to add your first entry',
                  action: _hasActiveFilters || _searchQuery.isNotEmpty
                      ? TextButton(
                          onPressed: _clearAllFilters,
                          child: const Text('Clear filters'),
                        )
                      : null,
                );
              }

              return RefreshIndicator(
                onRefresh: () async {
                  await HapticService.medium();
                  ref.invalidate(transactionListProvider);
                  ref.invalidate(customerListProvider);
                },
                child: Column(
                  children: [
                    // Results count
                    Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      child: Row(
                        children: [
                          Text(
                            '${filtered.length} ${filtered.length == 1 ? 'entry' : 'entries'}',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                          if (_hasActiveFilters || _searchQuery.isNotEmpty)
                            Text(
                              ' (filtered)',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _groupByCustomer
                          ? _buildGroupedList(filtered, customerMap)
                          : ListView.builder(
                              padding: const EdgeInsets.only(top: 4, bottom: 100),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) {
                                final tx = filtered[index];
                                return TransactionCard(
                                  transaction: tx,
                                  onTap: () => context.push('/transaction/${tx.id}'),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
            loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),
        ),
      ],
    );
  }

  Widget _buildGroupedList(List<Transaction> filtered, Map<String, Customer> customerMap) {
    // Group transactions by customerId
    final moneyFormat =
        NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

    final grouped = <String, List<Transaction>>{};
    for (final tx in filtered) {
      grouped.putIfAbsent(tx.customerId, () => []).add(tx);
    }

    final sortedKeys = grouped.keys.toList()
      ..sort((a, b) {
        final nameA = customerMap[a]?.name ?? 'Unknown';
        final nameB = customerMap[b]?.name ?? 'Unknown';
        return nameA.toLowerCase().compareTo(nameB.toLowerCase());
      });

    return ListView.builder(
      padding: const EdgeInsets.only(top: 4, bottom: 100),
      itemCount: sortedKeys.length,
      itemBuilder: (context, index) {
        final customerId = sortedKeys[index];
        final customer = customerMap[customerId];
        final txList = grouped[customerId]!;
        final isExpanded =
            _groupExpandedState[customerId] ?? !_collapseAllGroups;
        final totalAdvance = txList
          .where((t) => t.isAdvance)
          .fold<double>(0, (sum, t) => sum + t.amount);
        final totalDebt = txList
          .where((t) => t.isDebt)
          .fold<double>(0, (sum, t) => sum + t.amount);
        final net = totalAdvance - totalDebt;
        final netLabel = net > 0
          ? '${moneyFormat.format(net)} Advance'
          : net < 0
            ? '${moneyFormat.format(net.abs())} Debt'
            : 'Settled';
        final netColor =
          net >= 0 ? AppTheme.advance : AppTheme.debt;
        
        // Sort transactions within group by date descending
        txList.sort((a, b) => b.date.compareTo(a.date));

        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.primaryDark, AppTheme.primary],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          (customer?.name.isNotEmpty ?? false)
                              ? customer!.name[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: customer != null
                                ? () => context.push('/customer/$customerId')
                                : null,
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 2, vertical: 1),
                              child: Text(
                                customer?.name ?? 'Unknown Customer',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: customer != null
                                          ? AppTheme.primary
                                          : null,
                                    ),
                              ),
                            ),
                          ),
                          Text(
                            '${txList.length} ${txList.length == 1 ? 'entry' : 'entries'}',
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
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          netLabel,
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                color: netColor,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                        Text(
                          'A ${moneyFormat.format(totalAdvance)} · D ${moneyFormat.format(totalDebt)}',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _groupExpandedState[customerId] = !isExpanded;
                        });
                      },
                      icon: Icon(
                        isExpanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      tooltip: isExpanded
                          ? 'Hide transactions'
                          : 'Show transactions',
                    ),
                  ],
                ),
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox.shrink(),
                secondChild: Column(
                  children: txList
                      .map((tx) => Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 8),
                            child: TransactionCard(
                              transaction: tx,
                              onTap: () => context.push('/transaction/${tx.id}'),
                            ),
                          ))
                      .toList(),
                ),
                crossFadeState: isExpanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 200),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============ FILTER CHIP ============

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? activeColor;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = activeColor ?? Theme.of(context).colorScheme.primary;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? color
                : Theme.of(context)
                    .colorScheme
                    .outlineVariant
                    .withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: selected
                    ? color
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
        ),
      ),
    );
  }
}

// ============ ACTIVE FILTER PILL ============

class _ActiveFilterPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onRemove;

  const _ActiveFilterPill({
    required this.label,
    required this.icon,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.primary),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppTheme.primary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onRemove,
            child: Icon(Icons.close_rounded,
                size: 14, color: AppTheme.primary),
          ),
        ],
      ),
    );
  }
}
