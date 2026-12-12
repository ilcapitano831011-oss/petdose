import '../../data/data.dart';
import '../models/stock_alert.dart';

/// [Core Layer] 로컬 투약 알림 예약 및 재고 3일 치 이하 경고 푸시 관리 서비스
class ReminderService {
  const ReminderService({required this.gateway});

  final NotificationGateway gateway;

  bool get isEnabled => gateway.isEnabled;
  int get scheduledCount => gateway.scheduledCount;

  Future<void> initialize() => gateway.initialize();

  Future<bool> setEnabled(bool enabled) => gateway.setEnabled(enabled);

  /// 반려동물의 정기 투약 시간대(아침/점심/저녁)를 로컬 반복 알림으로 예약한다.
  Future<int> syncDailyReminders({
    required Pet pet,
    required List<Medication> medications,
  }) async {
    await gateway.cancelAll();
    if (!gateway.isEnabled) return 0;

    final bySlot = <ScheduleSlot, List<Medication>>{};
    for (final med in medications) {
      for (final entry in med.scheduleTimes) {
        if (!entry.slot.isScheduled) continue;
        bySlot.putIfAbsent(entry.slot, () => []).add(med);
      }
    }

    int count = 0;
    for (final entry in bySlot.entries) {
      final (hour, minute) = _slotDefaultHourMinute(entry.key);
      final medNames = entry.value.map((m) => m.name).join(', ');
      await gateway.scheduleDailyReminder(
        id: 100 + entry.key.index,
        title: '${pet.name} ${entry.key.labelKo} 투약 시간이에요',
        body: '$medNames — 앱에서 원탭으로 완료해주세요.',
        hour: hour,
        minute: minute,
      );
      count++;
    }
    return count;
  }

  /// 남은 재고가 3일 치 이하로 떨어졌을 때 즉시 로컬 경고 알림 발송
  Future<void> notifyLowStock({
    required Pet pet,
    required StockAlert alert,
  }) async {
    if (!gateway.isEnabled) return;
    await gateway.showImmediateAlert(
      id: 500 + alert.medication.id.hashCode.abs() % 400,
      title: '재처방/주문 필요 · ${pet.name}',
      body:
          '${alert.medication.name} 재고가 ${alert.formattedDaysRemaining}(${alert.medication.formattedStock})이에요.',
    );
  }

  /// 알림 설정 화면에서 바로 테스트할 수 있는 샘플 알림 발송
  Future<void> sendTestReminder(Pet pet) async {
    await gateway.showImmediateAlert(
      id: 999,
      title: 'PetDose 알림 테스트 · ${pet.name}',
      body: '투약 시간 알림과 재고 3일 전 경고가 정상적으로 작동하고 있어요.',
    );
  }

  (int hour, int minute) _slotDefaultHourMinute(ScheduleSlot slot) {
    switch (slot) {
      case ScheduleSlot.morning:
        return (8, 0);
      case ScheduleSlot.noon:
        return (13, 0);
      case ScheduleSlot.evening:
        return (20, 0);
      case ScheduleSlot.prn:
        return (12, 0);
    }
  }
}
