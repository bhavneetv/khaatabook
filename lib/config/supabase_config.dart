import 'env_config.dart';

class SupabaseConfig {
  static String get supabaseUrl => EnvConfig.required(EnvConfig.supabaseUrlKey);

  static String get supabaseAnonKey =>
      EnvConfig.required(EnvConfig.supabaseAnonKeyKey);
}
