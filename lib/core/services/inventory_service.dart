import '../../data/models/models.dart';
import '../models/stock_alert.dart';

/// [Core Layer] 약품·수액 재고 차감/복원 및 3일 치 이하 경고 계산 서비스
class InventoryService {
  const InventoryService();

  /// 재고 경고 임계값 (남은 재고가 3일 치 이하일 때 경고 배지/알림)
  static const double lowStockDaysThreshold = 3.0;

  /// 투약 완료 시 재고 차감 (실제 투여량 [amount] 지정 시 해당 양만큼, 미지정 시 처방량 차감)
  Medication deductStock(Medication medication, {double? amount}) {
    final deduction = (amount != null && amount > 0)
        ? amount
        : medication.dosageAmount;
    final nextStock =
        (medication.stockRemaining - deduction).clamp(0.0, double.infinity);
    // 부동소수점 오차 보정 (소수점 2자리 반올림)
    final rounded = (nextStock * 100).round() / 100;
    return medication.copyWith(stockRemaining: rounded);
  }

  /// 실행 취소(Undo) 시 차감된 재고 복원
  Medication restoreStock(Medication medication, {double? amount}) {
    final addition = (amount != null && amount > 0)
        ? amount
        : medication.dosageAmount;
    final restored = medication.stockRemaining + addition;
    final rounded = (restored * 100).round() / 100;
    return medication.copyWith(stockRemaining: rounded);
  }

  /// 재처방/구매 시 재고 보충(리필)
  Medication refillStock(Medication medication, double addedAmount) {
    if (addedAmount <= 0) return medication;
    final nextStock = medication.stockRemaining + addedAmount;
    final rounded = (nextStock * 100).round() / 100;
    return medication.copyWith(stockRemaining: rounded);
  }

  /// 남은 투약 가능 횟수
  int calculateDosesRemaining(Medication medication) {
    if (medication.dosageAmount <= 0) return 0;
    return (medication.stockRemaining / medication.dosageAmount).floor();
  }

  /// 반복 주기(매일/격일/특정 요일)를 반영한 1일 평균 소비량 기준 남은 일수 (수시 약품은 null 반환)
  double? calculateDaysRemaining(Medication medication) {
    final avgDailyDoses = medication.averageDailyScheduledDoses;
    if (avgDailyDoses <= 0 || medication.dosageAmount <= 0) {
      return null;
    }
    final dailyUsage = avgDailyDoses * medication.dosageAmount;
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
