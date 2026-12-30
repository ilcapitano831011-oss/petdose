import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// [Data Layer] Android/iOS 홈 화면 위젯과 오늘의 남은 투약 현황을 동기화하는 브리지.
/// 웹/데스크톱/테스트 환경에서는 예외 없이 안전하게 무시된다.
class HomeWidgetBridge {
  const HomeWidgetBridge();

  static const MethodChannel _channel =
      MethodChannel('com.petdose.petdose/home_widget');

  Future<void> syncTodaySummary({
    required String petName,
    required int completedCount,
    required int totalCount,
    required String nextDoseSummary,
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('updateWidget', {
        'petName': petName,
        'completedCount': completedCount,
        'totalCount': totalCount,
        'nextDoseSummary': nextDoseSummary,
      });
    } catch (_) {
      // 미지원 플랫폼 또는 위젯 미설치 상태는 안전 무시
    }
  }
}
