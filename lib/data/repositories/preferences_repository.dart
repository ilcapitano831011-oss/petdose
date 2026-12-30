import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_preferences.dart';

/// [Data Layer] 앱 환경 설정(온보딩, 다크모드, 큰 글씨, 바이탈 표시, 계정 연동) 저장소 인터페이스
abstract class AppPreferencesRepository {
  AppPreferences load();
  Future<void> save(AppPreferences preferences);
}

/// 테스트 및 메모리 전용 구현체
class InMemoryPreferencesRepository implements AppPreferencesRepository {
  InMemoryPreferencesRepository({
    AppPreferences? initial,
  }) : _current = initial ?? const AppPreferences(onboardingCompleted: true);

  AppPreferences _current;

  @override
  AppPreferences load() => _current;

  @override
  Future<void> save(AppPreferences preferences) async {
    _current = preferences;
  }
}

/// SharedPreferences 기반 영속 환경 설정 저장소
class SharedPreferencesAppRepository implements AppPreferencesRepository {
  SharedPreferencesAppRepository({
    required this._prefs,
    this.defaultOnboardingCompleted = false,
  });

  static const String _storageKey = 'petdose_app_preferences_v2';

  final SharedPreferences _prefs;
  final bool defaultOnboardingCompleted;

  @override
  AppPreferences load() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return AppPreferences(onboardingCompleted: defaultOnboardingCompleted);
    }
    try {
      return AppPreferences.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return AppPreferences(onboardingCompleted: defaultOnboardingCompleted);
    }
  }

  @override
  Future<void> save(AppPreferences preferences) async {
    await _prefs.setString(_storageKey, jsonEncode(preferences.toJson()));
  }
}
