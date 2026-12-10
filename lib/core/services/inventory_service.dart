import '../../data/models/models.dart';
import '../models/stock_alert.dart';

/// [Core Layer] 약품·수액 재고 차감/복원 및 3일 치 이하 경고 계산 서비스
class InventoryService {
  const InventoryService();

  /// 재고 경고 임계값 (남은 재고가 3일 치 이하일 때 경고 배지/알림)
  static const double lowStockDaysThreshold = 3.0;

  /// 투약 완료 시 재고 차감 (0 미만으로 내려가지 않도록 보정)
  Medication deductStock(Medication medication) {
    final nextStock =
        (medication.stockRemaining - medication.dosageAmount).clamp(0.0, double.infinity);
    // 부동소수점 오차 보정 (소수점 2자리 반올림)
    final rounded = (nextStock * 100).round() / 100;
    return medication.copyWith(stockRemaining: rounded);
  }

  /// 실행 취소(Undo) 시 차감된 재고 복원
  Medication restoreStock(Medication medication) {
    final restored = medication.stockRemaining + medication.dosageAmount;
    final rounded = (restored * 100).round() / 100;
    return medication.copyWith(stockRemaining: rounded);
  }

  /// 남은 투약 가능 횟수
  int calculateDosesRemaining(Medication medication) {
    if (medication.dosageAmount <= 0) return 0;
    return (medication.stockRemaining / medication.dosageAmount).floor();
  }

  /// 하루 정기 투약 횟수 기준 남은 일수 (수시 약품은 null 반환)
  double? calculateDaysRemaining(Medication medication) {
    final dailyDoses = medication.scheduledDosesPerDay;
    if (dailyDoses <= 0 || medication.dosageAmount <= 0) {
      return null;
    }
    final dailyUsage = dailyDoses * medication.dosageAmount;
    return medication.stockRemaining / dailyUsage;
  }

  /// 남은 재고가 3일 치 이하인지 판정
  bool isLowStock(Medication medication) {
    final days = calculateDaysRemaining(medication);
    if (days == null) {
      // 수시 약품은 남은 횟수가 2회 이하일 때 경고
      return calculateDosesRemaining(medication) <= 2;
    }
    return days <= lowStockDaysThreshold;
  }

  /// 반려동물의 모든 약품 중 재고 부족 경고 목록 추출 (긴급도 순 정렬)
  List<StockAlert> getLowStockAlerts(List<Medication> medications) {
    final alerts = <StockAlert>[];
    for (final med in medications) {
      final days = calculateDaysRemaining(med);
      if (days != null && days <= lowStockDaysThreshold) {
        alerts.add(
          StockAlert(
            medication: med,
            daysRemaining: days,
            dosesRemaining: calculateDosesRemaining(med),
          ),
        );
      } else if (days == null && calculateDosesRemaining(med) <= 2) {
        alerts.add(
          StockAlert(
            medication: med,
            daysRemaining: calculateDosesRemaining(med).toDouble(),
            dosesRemaining: calculateDosesRemaining(med),
          ),
        );
      }
    }
    alerts.sort((a, b) => a.daysRemaining.compareTo(b.daysRemaining));
    return alerts;
  }
}
