import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'config/env_config.dart';
import 'config/app_theme.dart';
import 'config/app_routes.dart';
import 'providers/theme_provider.dart';
import 'providers/haptic_provider.dart';
import 'providers/connectivity_provider.dart';
import 'services/connectivity_service.dart';
import 'services/google_drive_backup_service.dart';
import 'services/haptic_service.dart';
import 'services/sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Load environment values from asset bundle.
  await dotenv.load(fileName: '.env');
  EnvConfig.validateStartup();

  // Initialize Supabase
  await Supabase.initialize(
    url: SupabaseConfig.supabaseUrl,
    anonKey: SupabaseConfig.supabaseAnonKey,
  );

  // Initialize connectivity monitoring
  final connectivity = ConnectivityService();
  await connectivity.initialize();

  // Initialize sync service
  SyncService().initialize();

  // Run auto backup check if user enabled schedule and Drive is linked.
  unawaited(GoogleDriveBackupService().runScheduledBackupIfDue());

  runApp(
    const ProviderScope(
      child: SmartKhaataApp(),
    ),
  );
}

class SmartKhaataApp extends ConsumerWidget {
  const SmartKhaataApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(hapticEnabledProvider);

    ref.listen<bool>(isOnlineProvider, (previous, next) {
      if (previous == null || previous == next) return;
      if (!next) {
        unawaited(HapticService.offlineAlert());
      }
    });

    final themeMode = ref.watch(themeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Smart Khaata',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
