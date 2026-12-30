import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// [Data Layer] 로컬 푸시 알림 게이트웨이 인터페이스
abstract class NotificationGateway {
  bool get isEnabled;
  int get scheduledCount;

  Future<void> initialize();
  Future<bool> setEnabled(bool enabled);
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  });
  Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
  });
  Future<void> cancelAll();
}

/// `flutter_local_notifications` 기반 실제 로컬 알림 구현체 (Android / iOS / Web 안전 지원)
class LocalNotificationGateway implements NotificationGateway {
  LocalNotificationGateway({
    FlutterLocalNotificationsPlugin? plugin,
    this._prefs,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin() {
    _enabled = _prefs?.getBool(_enabledStorageKey) ?? true;
  }

  static const String _enabledStorageKey = 'petdose_notifications_enabled_v1';

  final FlutterLocalNotificationsPlugin _plugin;
  final SharedPreferences? _prefs;
  bool _initialized = false;
  bool _enabled = true;
  final Set<int> _scheduledIds = {};

  static const _doseChannel = AndroidNotificationDetails(
    'petdose_daily_doses',
    '투약 시간 알림',
    channelDescription: '아침/점심/저녁 정기 투약 및 피하수액 알림',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const _stockChannel = AndroidNotificationDetails(
    'petdose_low_stock',
    '재고 부족 경고',
    channelDescription: '약품·수액 남은 재고가 3일 치 이하일 때 경고 알림',
    importance: Importance.max,
    priority: Priority.max,
  );

  @override
  bool get isEnabled => _enabled;

  @override
  int get scheduledCount => _scheduledIds.length;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      _configureLocalTimeZone();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _plugin.initialize(settings: settings);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      }
      _initialized = true;
    } catch (_) {
      // 웹/헤드리스 환경에서 플러그인 초기화 미지원 시 안전하게 무시
      _initialized = false;
    }
  }

  @override
  Future<bool> setEnabled(bool enabled) async {
    _enabled = enabled;
    await _prefs?.setBool(_enabledStorageKey, enabled);
    if (!enabled) {
      await cancelAll();
    }
    return _enabled;
  }

  /// 기기의 실제 로컬 UTC 오프셋(예: KST UTC+9)에 맞는 타임존 위치를 설정한다.
  void _configureLocalTimeZone() {
    try {
      final offset = DateTime.now().timeZoneOffset;
      if (offset == const Duration(hours: 9)) {
        tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
        return;
      }
      for (final location in tz.timeZoneDatabase.locations.values) {
        if (location.currentTimeZone.offset == offset) {
          tz.setLocalLocation(location);
          return;
        }
      }
    } catch (_) {
      // 타임존 DB 매칭 실패 시 기본 tz.local 유지
    }
  }

  @override
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (!_enabled) return;
    _scheduledIds.add(id);
    if (!_initialized) return;

    try {
      final now = tz.TZDateTime.now(tz.local);
      var scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );
      if (scheduled.isBefore(now)) {
        scheduled = scheduled.add(const Duration(days: 1));
      }
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduled,
        notificationDetails: const NotificationDetails(
          android: _doseChannel,
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // 미지원 플랫폼에서는 예약 상태만 유지
    }
  }

  @override
  Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_enabled || !_initialized) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: _stockChannel,
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (_) {
      // 미지원 플랫폼 안전 무시
    }
  }

  @override
  Future<void> cancelAll() async {
    _scheduledIds.clear();
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }
}

/// 유닛/위젯 테스트용 경량 인메모리 알림 게이트웨이
class InMemoryNotificationGateway implements NotificationGateway {
  bool _enabled = true;
  final List<String> sentAlerts = [];
  final Map<int, String> scheduledReminders = {};

  @override
  bool get isEnabled => _enabled;

  @override
  int get scheduledCount => scheduledReminders.length;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> setEnabled(bool enabled) async {
    _enabled = enabled;
    if (!enabled) {
      scheduledReminders.clear();
    }
    return _enabled;
  }

  @override
  Future<void> scheduleDailyReminder({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    if (!_enabled) return;
    scheduledReminders[id] = '$hour:$minute $title — $body';
  }

  @override
  Future<void> showImmediateAlert({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_enabled) return;
    sentAlerts.add('$title — $body');
  }

  @override
  Future<void> cancelAll() async {
    scheduledReminders.clear();
  }
}
