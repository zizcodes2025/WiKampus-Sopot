import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/user_profile.dart';

enum RegistrationType { student, staff }

/// Thin wrapper around Supabase Auth and the `profiles` table.
///
/// The role is never sent or written from here. The database assigns it
/// in `handle_new_user()` (see database/19_staff_approval.sql).
class AuthRepository {
  AuthRepository(this._client);

  final SupabaseClient _client;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  User? get currentUser => _client.auth.currentUser;

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  /// Returns true when Supabase signed the user in immediately, which
  /// happens when email confirmation is turned off.
  Future<bool> register({
    required RegistrationType type,
    required String fullName,
    required String email,
    required String password,
    String? studentId,
    String? department,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName,
        'account_type': type.name,
        if (type == RegistrationType.student) 'student_id': studentId,
        if (type == RegistrationType.staff) 'department': department,
      },
    );

    if (response.user == null) {
      throw const AuthException('Account registration was unsuccessful.');
    }

    return response.session != null;
  }

  Future<void> signOut() => _client.auth.signOut();

  /// Reads the signed-in user's own profile. RLS only returns that row.
  Future<UserProfile?> fetchProfile(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    return row == null ? null : UserProfile.fromMap(row);
  }
}
