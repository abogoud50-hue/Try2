class SupabaseConfig {
  const SupabaseConfig._();

  static const url = 'https://gnggqsluehfkhcmgftwg.supabase.co';

  static const anonKey =
      'sb_publishable_SlLTWL0e8_YMViaQ-kbHTg_MJrBmyN2';

  static bool get isConfigured =>
      !url.contains('YOUR-PROJECT') &&
      !anonKey.startsWith('YOUR-');
}
