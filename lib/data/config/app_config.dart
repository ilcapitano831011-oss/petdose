/// 앱 환경 설정 (`--dart-define` 주입)
abstract final class AppConfig {
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  // Phase 4: RevenueCat API Keys (App Store / Google Play 출시 시 주입)
  static const String revenueCatIosKey =
      String.fromEnvironment('REVENUECAT_IOS_KEY');
  static const String revenueCatAndroidKey =
      String.fromEnvironment('REVENUECAT_ANDROID_KEY');

  /// Supabase URL과 Anon Key가 모두 주입되었을 때 실제 실시간 동기화 모드로 동작한다.
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// RevenueCat 키가 주입되었는지 여부
  static bool get isRevenueCatConfigured =>
      revenueCatIosKey.isNotEmpty || revenueCatAndroidKey.isNotEmpty;
}
