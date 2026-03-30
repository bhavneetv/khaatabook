import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  static final _supabase = Supabase.instance.client;

  static User? get currentUser => _supabase.auth.currentUser;
  static String? get userId => currentUser?.id;
  static bool get isLoggedIn => currentUser != null;

  static Stream<AuthState> get authStateChanges =>
      _supabase.auth.onAuthStateChange;

  /// Sign in with Google via Supabase OAuth
  static Future<bool> signInWithGoogle() async {
    try {
      final success = await _supabase.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'io.supabase.khaatabook://login-callback/',
      );
      return success;
    } catch (e) {
      throw Exception('Google sign-in failed: $e');
    }
  }

  /// Sign in with email/password (fallback)
  static Future<AuthResponse> signInWithEmail(
      String email, String password) async {
    return await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Sign up with email/password
  static Future<AuthResponse> signUpWithEmail(
      String email, String password, String fullName) async {
    return await _supabase.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
    );
  }

  /// Sign out
  static Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  /// Get user profile from profiles table
  static Future<Map<String, dynamic>?> getProfile() async {
    if (userId == null) return null;
    try {
      final response =
          await _supabase.from('profiles').select().eq('id', userId!).single();
      return response;
    } catch (e) {
      return null;
    }
  }

  /// Update user profile
  static Future<void> updateProfile({String? fullName}) async {
    if (userId == null) return;
    await _supabase.from('profiles').update({
      if (fullName != null) 'full_name': fullName,
    }).eq('id', userId!);
  }
}
