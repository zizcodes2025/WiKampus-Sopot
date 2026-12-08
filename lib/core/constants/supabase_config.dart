/// Supabase connection settings, supplied at build time.
///
/// Run the app with:
///   flutter run --dart-define-from-file=supabase.json
///
/// `supabase.json` is git-ignored and must define `SUPABASE_URL` and
/// `SUPABASE_PUBLISHABLE_KEY`. Only the publishable (anon) key belongs in the
/// app. A secret or service-role key would ship inside the app binary.
class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');

  static const String publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  /// True when the supplied key is a Supabase secret key, which must never be
  /// used in a client application.
  static bool get usesSecretKey => publishableKey.startsWith('sb_secret_');
}
