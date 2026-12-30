/// 앱 테마 설정 (야간 간병용 다크모드 지원)
enum AppThemePreference {
  system('system', '시스템 설정'),
  light('light', '라이트'),
  dark('dark', '다크 (야간 간병)');

  const AppThemePreference(this.value, this.labelKo);

  final String value;
  final String labelKo;

  static AppThemePreference fromValue(String? value) {
    for (final mode in AppThemePreference.values) {
      if (mode.value == value) return mode;
    }
    return AppThemePreference.system;
  }
}

/// 소셜 로그인 계정 연동 제공자 (Apple / Google / Kakao)
enum SocialAuthProvider {
  apple('apple', 'Apple'),
  google('google', 'Google'),
  kakao('kakao', '카카오');

  const SocialAuthProvider(this.value, this.labelKo);

  final String value;
  final String labelKo;
}

/// 앱 전역 사용자 환경 설정 (온보딩, 다크모드, 시니어 큰 글씨, 바이탈 카드 표시)
class AppPreferences {
  const AppPreferences({
    this.onboardingCompleted = false,
    this.isDemoMode = false,
    this.themePreference = AppThemePreference.light,
    this.largeTextMode = false,
    this.showVitalCard = true,
    this.linkedProvider,
    this.linkedEmail,
  });

  final bool onboardingCompleted;
  final bool isDemoMode;
  final AppThemePreference themePreference;
  final bool largeTextMode;
  final bool showVitalCard;
  final SocialAuthProvider? linkedProvider;
  final String? linkedEmail;

  AppPreferences copyWith({
    bool? onboardingCompleted,
    bool? isDemoMode,
    AppThemePreference? themePreference,
    bool? largeTextMode,
    bool? showVitalCard,
    SocialAuthProvider? linkedProvider,
    bool clearLinkedAccount = false,
    String? linkedEmail,
  }) {
    return AppPreferences(
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      themePreference: themePreference ?? this.themePreference,
      largeTextMode: largeTextMode ?? this.largeTextMode,
      showVitalCard: showVitalCard ?? this.showVitalCard,
      linkedProvider:
          clearLinkedAccount ? null : (linkedProvider ?? this.linkedProvider),
      linkedEmail:
          clearLinkedAccount ? null : (linkedEmail ?? this.linkedEmail),
    );
  }

  factory AppPreferences.fromJson(Map<String, dynamic> json) {
    final providerRaw = json['linked_provider'] as String?;
    SocialAuthProvider? provider;
    if (providerRaw != null) {
      for (final p in SocialAuthProvider.values) {
        if (p.value == providerRaw) {
          provider = p;
          break;
        }
      }
    }
    return AppPreferences(
      onboardingCompleted: json['onboarding_completed'] as bool? ?? false,
      isDemoMode: json['is_demo_mode'] as bool? ?? false,
      themePreference:
          AppThemePreference.fromValue(json['theme_preference'] as String?),
      largeTextMode: json['large_text_mode'] as bool? ?? false,
      showVitalCard: json['show_vital_card'] as bool? ?? true,
      linkedProvider: provider,
      linkedEmail: json['linked_email'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'onboarding_completed': onboardingCompleted,
      'is_demo_mode': isDemoMode,
      'theme_preference': themePreference.value,
      'large_text_mode': largeTextMode,
      'show_vital_card': showVitalCard,
      if (linkedProvider != null) 'linked_provider': linkedProvider!.value,
      if (linkedEmail != null) 'linked_email': linkedEmail,
    };
  }
}
