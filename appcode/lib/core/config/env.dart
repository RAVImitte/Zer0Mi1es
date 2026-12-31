abstract final class Env {
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://placeholder.supabase.co',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'placeholder_key',
  );

  /// False when the build was made without `--dart-define-from-file=.env`.
  static const isConfigured = supabaseUrl != 'https://placeholder.supabase.co' &&
      supabaseAnonKey != 'placeholder_key';
}
