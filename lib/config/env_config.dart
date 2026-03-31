import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class EnvConfig {
  static const String supabaseUrlKey = 'SUPABASE_URL';
  static const String supabaseAnonKeyKey = 'SUPABASE_ANON_KEY';
  static const String googleDriveApiKey = 'GOOGLE_DRIVE_API_KEY';
  static const String googleDriveClientIdKey = 'GOOGLE_DRIVE_CLIENT_ID';
  static const String googleDriveServerClientIdKey =
      'GOOGLE_DRIVE_SERVER_CLIENT_ID';

  static String required(String key) {
    final value = dotenv.env[key]?.trim();
    if (value == null || value.isEmpty) {
      throw StateError('Missing required env variable: $key');
    }
    return value;
  }

  static String? optional(String key) {
    final value = dotenv.env[key]?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  static void validateStartup() {
    required(supabaseUrlKey);
    required(supabaseAnonKeyKey);

    // Drive backup can still run without these, but sign-in/backup features
    // may be unavailable.
    final hasClient = optional(googleDriveClientIdKey) != null;
    final hasServerClient = optional(googleDriveServerClientIdKey) != null;
    if (!hasClient || !hasServerClient) {
      debugPrint(
        'Google Drive env keys are missing or incomplete. '
        'Backup sign-in may not work.',
      );
    }
  }
}
