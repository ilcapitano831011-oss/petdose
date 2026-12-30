import '../../data/models/models.dart';

/// 홈 화면에 노출되는 오늘의 투약/수액 단위 카드 모델
class TodayDoseItem {
  const TodayDoseItem({
    required this.medication,
    required this.scheduleEntry,
    required this.daysRemaining,
    required this.isLowStock,
    this.completedLog,
    this.recommendedSite,
    this.lastInjectionSite,
    this.isOverdue = false,
  });

  final Medication medication;
  final ScheduleEntry scheduleEntry;
  final DoseLog? completedLog;
  final InjectionSite? recommendedSite;
  final InjectionSite? lastInjectionSite;
  final double? daysRemaining; // 수시(PRN) 약품은 null 가능
  final bool isLowStock;

  /// 예정 시각이 지났는데 아직 미완료인 경우 true (앰버 지연 강조용)
  final bool isOverdue;

  bool get isCompleted => completedLog != null;

  /// 고유 키 (약품 ID + 시간대 슬롯)
  String get itemKey => '${medication.id}_${scheduleEntry.slot.value}';
}
