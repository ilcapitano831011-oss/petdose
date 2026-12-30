import '../../data/data.dart';
import '../models/today_dose_item.dart';
import 'injection_site_service.dart';
import 'inventory_service.dart';
import 'reminder_service.dart';

/// 투약 완료 처리 결과
class DoseCompletionResult {
  const DoseCompletionResult.success({
    required this.log,
    required this.updatedMedication,
    required this.triggeredLowStockAlert,
  })  : isDuplicateBlocked = false,
        existingLog = null;

  const DoseCompletionResult.duplicateBlocked({
    required this.existingLog,
  })  : isDuplicateBlocked = true,
        log = null,
        updatedMedication = null,
        triggeredLowStockAlert = false;

  final bool isDuplicateBlocked;
  final DoseLog? log;
  final DoseLog? existingLog;
  final Medication? updatedMedication;
  final bool triggeredLowStockAlert;
}

/// 투약 실행 취소(Undo) 처리 결과
class DoseUndoResult {
  const DoseUndoResult({
    required this.removedLog,
    required this.restoredMedication,
  });

  final DoseLog removedLog;
  final Medication restoredMedication;
}

/// [Core Layer] 오늘의 투약 스케줄 구성, 중복 투약 검증, 원탭 완료/실행 취소 서비스
class DoseService {
  const DoseService({
    required this.repository,
    required this.inventoryService,
    required this.injectionSiteService,
  });

  final PetDoseRepository repository;
  final InventoryService inventoryService;
  final InjectionSiteService injectionSiteService;

  /// 오늘 날짜의 시간대별 투약 카드 목록 생성 (하위 호환 래퍼)
  List<TodayDoseItem> getTodaySchedule(String petId, {DateTime? now}) {
    final referenceNow = now ?? DateTime.now();
    return getScheduleForDate(
      petId,
      date: referenceNow,
      now: referenceNow,
    );
  }

  /// 특정 날짜(어제/오늘/지난주)의 반복 주기가 반영된 시간대별 투약 카드 목록 생성
  List<TodayDoseItem> getScheduleForDate(
    String petId, {
    required DateTime date,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final targetDate = DateTime(date.year, date.month, date.day);
    final todayDate = DateTime(referenceNow.year, referenceNow.month, referenceNow.day);
    final isToday = _isSameDay(targetDate, todayDate);
    final isPastDay = targetDate.isBefore(todayDate);

    final pet = repository.getPetById(petId);
    final avoidedSites = pet?.avoidedSites.toSet() ?? const <InjectionSite>{};
    final medications = repository.getMedicationsForPet(petId);
    final allLogs = repository.getDoseLogsForPet(petId);

    final items = <TodayDoseItem>[];
    for (final med in medications) {
      final medLogs = allLogs.where((l) => l.medicationId == med.id).toList();
      final scheduledToday = med.isScheduledOn(targetDate);
      final hasLogOnDate =
          medLogs.any((l) => _isSameDay(l.administeredAt, targetDate));
      // 해당 날짜에 예정되지 않았고 기록도 없으면 표시하지 않음 (격일/요일 지정 약품)
      if (!scheduledToday && !hasLogOnDate) continue;

      final lastInjectionLog = med.type.requiresInjectionSite
          ? injectionSiteService.findLatestInjectionLog(medLogs)
          : null;
      final recommendedSite = med.type.requiresInjectionSite
          ? injectionSiteService.recommendNextSite(
              lastInjectionLog?.injectionSite,
              avoidedSites: avoidedSites,
            )
          : null;
      final daysRemaining = inventoryService.calculateDaysRemaining(med);
      final lowStock = inventoryService.isLowStock(med);

      for (final entry in med.scheduleTimes) {
        final dayLog = _findLogForDayAndSlot(
          medLogs,
          targetDate: targetDate,
          slot: entry.slot,
        );
        if (!scheduledToday && dayLog == null) continue;

        final isOverdue = _isEntryOverdue(
          entry: entry,
          isCompleted: dayLog != null,
          isToday: isToday,
          isPastDay: isPastDay,
          referenceNow: referenceNow,
          targetDate: targetDate,
        );

        items.add(
          TodayDoseItem(
            medication: med,
            scheduleEntry: entry,
            completedLog: dayLog,
            recommendedSite: recommendedSite,
            lastInjectionSite: lastInjectionLog?.injectionSite,
            daysRemaining: daysRemaining,
            isLowStock: lowStock,
            isOverdue: isOverdue,
          ),
        );
      }
    }

    // 시간대 순 정렬: 아침 → 점심 → 저녁 → 수시, 동일 시간대 내 지연·미완료 우선
    items.sort((a, b) {
      final slotCompare =
          a.scheduleEntry.slot.index.compareTo(b.scheduleEntry.slot.index);
      if (slotCompare != 0) return slotCompare;
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      if (a.isOverdue != b.isOverdue) {
        return a.isOverdue ? -1 : 1;
      }
      return a.medication.name.compareTo(b.medication.name);
    });
    return items;
  }

  bool _isEntryOverdue({
    required ScheduleEntry entry,
    required bool isCompleted,
    required bool isToday,
    required bool isPastDay,
    required DateTime referenceNow,
    required DateTime targetDate,
  }) {
    if (isCompleted || !entry.slot.isScheduled) return false;
    if (isPastDay) return true;
    if (!isToday) return false;
    final (hour, minute) =
        ReminderService.parseTimeLabel(entry.timeLabel, entry.slot);
    final scheduledAt = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      hour,
      minute,
    );
    // 예정 시각으로부터 30분 이상 지났으면 지연 강조
    return referenceNow.isAfter(scheduledAt.add(const Duration(minutes: 30)));
  }

  /// 원탭 투약 완료 처리 + 중복 투약 검증 + 실제 투여량 기준 재고 차감
  DoseCompletionResult completeDose({
    required String medicationId,
    required ScheduleSlot slot,
    required String loggedByNickname,
    InjectionSite? injectionSite,
    List<SymptomTag> symptomTags = const [],
    DateTime? administeredAt,
    double? actualDosage,
    String? memo,
  }) {
    final timestamp = administeredAt ?? DateTime.now();
    final medication = repository.getMedicationById(medicationId);
    if (medication == null) {
      throw StateError('약품을 찾을 수 없습니다: $medicationId');
    }

    // 정기 슬롯(아침/점심/저녁)은 같은 날 중복 투약 방지 검증
    if (slot.isScheduled) {
      final medLogs = repository.getDoseLogsForMedication(medicationId);
      final duplicate = _findLogForDayAndSlot(
        medLogs,
        targetDate: timestamp,
        slot: slot,
      );
      if (duplicate != null) {
        return DoseCompletionResult.duplicateBlocked(existingLog: duplicate);
      }
    }

    // 주사/수액인데 부위가 지정되지 않은 경우 추천 부위 자동 적용 (피하기 부위 제외)
    var resolvedSite = injectionSite;
    if (medication.type.requiresInjectionSite && resolvedSite == null) {
      final pet = repository.getPetById(medication.petId);
      final avoidedSites = pet?.avoidedSites.toSet() ?? const <InjectionSite>{};
      final medLogs = repository.getDoseLogsForMedication(medicationId);
      final latest = injectionSiteService.findLatestInjectionLog(medLogs);
      resolvedSite = injectionSiteService.recommendNextSite(
        latest?.injectionSite,
        avoidedSites: avoidedSites,
      );
    }

    final normalizedActualDosage =
        (actualDosage != null && actualDosage > 0) ? actualDosage : null;
    final trimmedMemo = memo?.trim();

    final createdLog = repository.addDoseLog(
      DoseLog(
        id: '',
        medicationId: medicationId,
        loggedByNickname: loggedByNickname,
        administeredAt: timestamp,
        scheduleSlot: slot,
        injectionSite: resolvedSite,
        symptomTags: symptomTags,
        actualDosage: normalizedActualDosage,
        memo: (trimmedMemo != null && trimmedMemo.isNotEmpty)
            ? trimmedMemo
            : null,
      ),
    );

    final wasLowStock = inventoryService.isLowStock(medication);
    final updatedMedication = repository.updateMedication(
      inventoryService.deductStock(
        medication,
        amount: normalizedActualDosage,
      ),
    );
    final isNowLowStock = inventoryService.isLowStock(updatedMedication);

    return DoseCompletionResult.success(
      log: createdLog,
      updatedMedication: updatedMedication,
      triggeredLowStockAlert: !wasLowStock && isNowLowStock,
    );
  }

  /// 실행 취소(Undo): 기록 삭제 및 차감된 실제 투여량 재고 복원
  DoseUndoResult? undoDose(String logId) {
    final removed = repository.removeDoseLog(logId);
    if (removed == null) return null;

    final medication = repository.getMedicationById(removed.medicationId);
    if (medication == null) return null;

    final restored = repository.updateMedication(
      inventoryService.restoreStock(
        medication,
        amount: removed.actualDosage,
      ),
    );

    return DoseUndoResult(
      removedLog: removed,
      restoredMedication: restored,
    );
  }

  /// 새 약품 등록 (반복 주기 지원)
  Medication registerMedication({
    required String petId,
    required String name,
    required MedicationType type,
    required double dosageAmount,
    required String dosageUnit,
    required double stockRemaining,
    required List<ScheduleEntry> scheduleTimes,
    RecurrenceType recurrenceType = RecurrenceType.daily,
    int intervalDays = 1,
    List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
    DateTime? startDate,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('약품 이름을 입력해주세요.');
    }
    if (dosageAmount <= 0) {
      throw ArgumentError('1회 투여량은 0보다 커야 합니다.');
    }
    if (stockRemaining < 0) {
      throw ArgumentError('총 보유량은 0 이상이어야 합니다.');
    }
    if (scheduleTimes.isEmpty) {
      throw ArgumentError('투약 시간대를 최소 1개 이상 선택해주세요.');
    }

    return repository.addMedication(
      Medication(
        id: '',
        petId: petId,
        name: trimmedName,
        type: type,
        dosageAmount: dosageAmount,
        dosageUnit: dosageUnit.trim().isEmpty
            ? type.defaultUnit
            : dosageUnit.trim(),
        stockRemaining: stockRemaining,
        scheduleTimes: scheduleTimes,
        recurrenceType: recurrenceType,
        intervalDays: intervalDays < 1 ? 1 : intervalDays,
        weekdays: weekdays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : weekdays,
        startDate: startDate ?? DateTime.now(),
      ),
    );
  }

  /// 기존 약품 정보(이름, 용량, 재고, 투약 시간, 반복 주기) 수정
  Medication updateMedication({
    required String medicationId,
    required String name,
    required MedicationType type,
    required double dosageAmount,
    required String dosageUnit,
    required double stockRemaining,
    required List<ScheduleEntry> scheduleTimes,
    RecurrenceType? recurrenceType,
    int? intervalDays,
    List<int>? weekdays,
    DateTime? startDate,
  }) {
    final existing = repository.getMedicationById(medicationId);
    if (existing == null) {
      throw StateError('약품을 찾을 수 없습니다: $medicationId');
    }
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('약품 이름을 입력해주세요.');
    }
    if (dosageAmount <= 0) {
      throw ArgumentError('1회 투여량은 0보다 커야 합니다.');
    }
    if (stockRemaining < 0) {
      throw ArgumentError('총 보유량은 0 이상이어야 합니다.');
    }
    if (scheduleTimes.isEmpty) {
      throw ArgumentError('투약 시간대를 최소 1개 이상 선택해주세요.');
    }

    return repository.updateMedication(
      existing.copyWith(
        name: trimmedName,
        type: type,
        dosageAmount: dosageAmount,
        dosageUnit: dosageUnit.trim().isEmpty
            ? type.defaultUnit
            : dosageUnit.trim(),
        stockRemaining: stockRemaining,
        scheduleTimes: scheduleTimes,
        recurrenceType: recurrenceType ?? existing.recurrenceType,
        intervalDays: intervalDays ?? existing.intervalDays,
        weekdays: weekdays ?? existing.weekdays,
        startDate: startDate ?? existing.startDate,
      ),
    );
  }

  /// 약품 삭제
  Medication? deleteMedication(String medicationId) {
    return repository.deleteMedication(medicationId);
  }

  /// 빠른 재고 보충(리필)
  Medication? refillMedicationStock({
    required String medicationId,
    required double addedAmount,
  }) {
    if (addedAmount <= 0) return null;
    final existing = repository.getMedicationById(medicationId);
    if (existing == null) return null;
    return repository.updateMedication(
      inventoryService.refillStock(existing, addedAmount),
    );
  }

  DoseLog? _findLogForDayAndSlot(
    List<DoseLog> logs, {
    required DateTime targetDate,
    required ScheduleSlot slot,
  }) {
    for (final log in logs) {
      if (_isSameDay(log.administeredAt, targetDate) &&
          log.scheduleSlot == slot) {
        return log;
      }
    }
    return null;
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
