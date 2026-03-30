import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io';
import '../config/app_theme.dart';
import '../providers/theme_provider.dart';
import '../providers/connectivity_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../services/transaction_service.dart';
import '../services/customer_service.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeProvider);
    final isOnline = ref.watch(isOnlineProvider);
    final transactionsAsync = ref.watch(transactionListProvider);
    final customersAsync = ref.watch(customerListProvider);
    final isDark = themeMode == ThemeMode.dark;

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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Profile section
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primaryDark, AppTheme.primary],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.person_rounded,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AuthService.currentUser
                              ?.userMetadata?['full_name'] ??
                          AuthService.currentUser
                              ?.userMetadata?['name'] ??
                          'User',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AuthService.currentUser?.email ?? '',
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
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (isOnline ? AppTheme.advance : Colors.orange)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isOnline
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_off_rounded,
                      size: 14,
                      color: isOnline ? AppTheme.advance : Colors.orange,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isOnline ? 'Synced' : 'Offline',
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(
                            color:
                                isOnline ? AppTheme.advance : Colors.orange,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Appearance
        _SectionTitle(title: 'Appearance'),
        const SizedBox(height: 8),
        _SettingsTile(
          icon: Icons.dark_mode_rounded,
          title: 'Dark Mode',
          trailing: Switch.adaptive(
            value: isDark,
            onChanged: (_) =>
                ref.read(themeProvider.notifier).toggleTheme(),
            activeThumbColor: AppTheme.primary,
          ),
          onTap: () =>
              ref.read(themeProvider.notifier).toggleTheme(),
        ),

        const SizedBox(height: 24),

        // Data
        _SectionTitle(title: 'Data & Backup'),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: FilledButton.icon(
            onPressed: () async {
              if (!isOnline) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('You are offline. Connect to sync data.'),
                  ),
                );
                return;
              }

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    pendingSyncCount > 0
                        ? 'Syncing $pendingSyncCount pending item(s)...'
                        : 'Syncing latest data...',
                  ),
                ),
              );

              await SyncService().syncAll();
              ref.invalidate(transactionListProvider);
              ref.invalidate(customerListProvider);

              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Sync complete!'),
                  backgroundColor: AppTheme.advance,
                ),
              );
            },
            icon: const Icon(Icons.sync_rounded),
            label: Text(
              pendingSyncCount > 0
                  ? 'Sync Now ($pendingSyncCount pending)'
                  : 'Sync Now',
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        _SettingsTile(
          icon: Icons.sync_rounded,
          title: 'Sync Status',
          subtitle: pendingSyncCount > 0
              ? '$pendingSyncCount item(s) waiting to sync'
              : (isOnline
                  ? 'All data is synced'
                  : 'Offline - changes will sync later'),
          onTap: null,
        ),
        const SizedBox(height: 2),
        _SettingsTile(
          icon: Icons.download_rounded,
          title: 'Export Data',
          subtitle: 'Export as JSON and share',
          onTap: () => _exportData(context),
        ),

        const SizedBox(height: 24),

        // Account
        _SectionTitle(title: 'Account'),
        const SizedBox(height: 8),
        _SettingsTile(
          icon: Icons.logout_rounded,
          title: 'Sign Out',
          titleColor: AppTheme.debt,
          onTap: () => _signOut(context),
        ),
        const SizedBox(height: 40),

        // App info
        Center(
          child: Text(
            'SmartKhaata v1.0.0',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ),
        const SizedBox(height: 100),
      ],
    );
  }

  void _signOut(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out',
                style: TextStyle(color: AppTheme.debt)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await AuthService.signOut();
      if (context.mounted) context.go('/login');
    }
  }

  void _exportData(BuildContext context) async {
    try {
      final customers = await CustomerService.getCustomers();
      final transactions = await TransactionService.getTransactions();

      final data = {
        'exported_at': DateTime.now().toIso8601String(),
        'customers': customers.map((c) => c.toJson()).toList(),
        'transactions': transactions.map((t) => t.toJson()).toList(),
      };

      final jsonStr =
          const JsonEncoder.withIndent('  ').convert(data);
      final dir = await getApplicationDocumentsDirectory();
      final file = File(
          '${dir.path}/smartkhaata_backup_${DateTime.now().millisecondsSinceEpoch}.json');
      await file.writeAsString(jsonStr);

      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'SmartKhaata Data Backup',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? titleColor;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: (titleColor ?? Theme.of(context).colorScheme.primary)
                        .withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon,
                      color: titleColor ??
                          Theme.of(context).colorScheme.primary,
                      size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: titleColor,
                            ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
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
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
