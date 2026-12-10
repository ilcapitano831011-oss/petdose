import '../../data/models/models.dart';

/// 재고 부족 경고 모델 (남은 재고 3일 치 이하)
class StockAlert {
  const StockAlert({
    required this.medication,
    required this.daysRemaining,
    required this.dosesRemaining,
  });

  final Medication medication;
  final double daysRemaining;
  final int dosesRemaining;

  String get formattedDaysRemaining {
    if (daysRemaining <= 0) return '재고 소진';
    if (daysRemaining < 1) return '1일 미만';
    final rounded = (daysRemaining * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) {
      return '${rounded.toInt()}일 치 남음';
    }
    return '${rounded.toStringAsFixed(1)}일 치 남음';
  }
}
