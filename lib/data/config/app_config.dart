/// 앱 환경 설정 (`--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`)
abstract final class AppConfig {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Supabase URL과 Anon Key가 모두 주입되었을 때 실제 실시간 동기화 모드로 동작한다.
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
