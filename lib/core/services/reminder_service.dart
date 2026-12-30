import '../../data/data.dart';
import '../models/stock_alert.dart';

/// UI 표시용 예약 투약 알림 요약 모델
class ScheduledReminderPreview {
  const ScheduledReminderPreview({
    required this.petName,
    required this.timeLabel,
    required this.slotLabel,
    required this.medicationNames,
  });

  final String petName;
  final String timeLabel;
  final String slotLabel;
  final List<String> medicationNames;
}

/// [Core Layer] 로컬 투약 알림 예약 및 재고 3일 치 이하 경고 푸시 관리 서비스
class ReminderService {
  const ReminderService({required this.gateway});

  final NotificationGateway gateway;

  bool get isEnabled => gateway.isEnabled;
  int get scheduledCount => gateway.scheduledCount;

  Future<void> initialize() => gateway.initialize();

  Future<bool> setEnabled(bool enabled) => gateway.setEnabled(enabled);

  /// 단일 반려동물의 정기 투약 시간대를 로컬 반복 알림으로 예약한다.
  Future<int> syncDailyReminders({
    required Pet pet,
    required List<Medication> medications,
  }) {
    return syncAllPetReminders({pet: medications});
  }

  /// 가족 내 모든 반려동물의 실제 설정 시간(`HH:mm`)을 기준으로 일일 반복 알림을 예약한다.
  Future<int> syncAllPetReminders(
    Map<Pet, List<Medication>> petMedications,
  ) async {
    await gateway.cancelAll();
    if (!gateway.isEnabled) return 0;

    int count = 0;
    int notificationId = 100;

    for (final petEntry in petMedications.entries) {
      final pet = petEntry.key;
      final grouped = _groupScheduledEntries(petEntry.value);

      for (final group in grouped) {
        final medNames = group.medications.map((m) => m.name).join(', ');
        await gateway.scheduleDailyReminder(
          id: notificationId++,
          title: '${pet.name} ${group.slot.labelKo}(${group.timeLabel}) 투약 시간이에요',
          body: '$medNames — 앱에서 원탭으로 완료해주세요.',
          hour: group.hour,
          minute: group.minute,
        );
        count++;
      }
    }
    return count;
  }

  /// 설정 시트에서 실제 예약될 알림 목록을 미리보기로 생성한다.
  List<ScheduledReminderPreview> buildReminderPreviews(
    Map<Pet, List<Medication>> petMedications,
  ) {
    final previews = <ScheduledReminderPreview>[];
    for (final petEntry in petMedications.entries) {
      final grouped = _groupScheduledEntries(petEntry.value);
      for (final group in grouped) {
        previews.add(
          ScheduledReminderPreview(
            petName: petEntry.key.name,
            timeLabel: group.timeLabel,
            slotLabel: group.slot.labelKo,
            medicationNames: group.medications.map((m) => m.name).toList(),
          ),
        );
      }
    }
    previews.sort((a, b) => a.timeLabel.compareTo(b.timeLabel));
    return previews;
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

  List<_GroupedReminderSlot> _groupScheduledEntries(
    List<Medication> medications,
  ) {
    final byTimeKey = <String, _GroupedReminderSlot>{};
    for (final med in medications) {
      for (final entry in med.scheduleTimes) {
        if (!entry.slot.isScheduled) continue;
        final (hour, minute) = parseTimeLabel(entry.timeLabel, entry.slot);
        final timeLabel =
            '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
        final key = '${entry.slot.value}_$timeLabel';
        byTimeKey
            .putIfAbsent(
              key,
              () => _GroupedReminderSlot(
                slot: entry.slot,
                hour: hour,
                minute: minute,
                timeLabel: timeLabel,
                medications: [],
              ),
            )
            .medications
            .add(med);
      }
    }
    final list = byTimeKey.values.toList()
      ..sort((a, b) {
        final minA = a.hour * 60 + a.minute;
        final minB = b.hour * 60 + b.minute;
        return minA.compareTo(minB);
      });
    return list;
  }

  /// `"07:30"` 같은 문자열을 `(hour, minute)`으로 파싱하며 실패 시 슬롯 기본 시각을 반환한다.
  static (int hour, int minute) parseTimeLabel(
    String timeLabel,
    ScheduleSlot fallbackSlot,
  ) {
    final parts = timeLabel.trim().split(':');
    if (parts.length == 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null && h >= 0 && h <= 23 && m >= 0 && m <= 59) {
        return (h, m);
      }
    }
    return _slotDefaultHourMinute(fallbackSlot);
  }

  static (int hour, int minute) _slotDefaultHourMinute(ScheduleSlot slot) {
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

class _GroupedReminderSlot {
  _GroupedReminderSlot({
    required this.slot,
    required this.hour,
    required this.minute,
    required this.timeLabel,
    required this.medications,
  });

  final ScheduleSlot slot;
  final int hour;
  final int minute;
  final String timeLabel;
  final List<Medication> medications;
}
