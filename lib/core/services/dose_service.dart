import '../../data/data.dart';
import '../models/today_dose_item.dart';
import 'injection_site_service.dart';
import 'inventory_service.dart';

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

  /// 특정 날짜(기본: 오늘)의 시간대별 투약 카드 목록 생성
  List<TodayDoseItem> getTodaySchedule(String petId, {DateTime? now}) {
    final targetDate = now ?? DateTime.now();
    final pet = repository.getPetById(petId);
    final avoidedSites = pet?.avoidedSites.toSet() ?? const <InjectionSite>{};
    final medications = repository.getMedicationsForPet(petId);
    final allLogs = repository.getDoseLogsForPet(petId);

    final items = <TodayDoseItem>[];
    for (final med in medications) {
      final medLogs =
          allLogs.where((l) => l.medicationId == med.id).toList();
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
        final todayLog = _findLogForDayAndSlot(
          medLogs,
          targetDate: targetDate,
          slot: entry.slot,
        );
        items.add(
          TodayDoseItem(
            medication: med,
            scheduleEntry: entry,
            completedLog: todayLog,
            recommendedSite: recommendedSite,
            lastInjectionSite: lastInjectionLog?.injectionSite,
            daysRemaining: daysRemaining,
            isLowStock: lowStock,
          ),
        );
      }
    }

    // 시간대 순 정렬: 아침 → 점심 → 저녁 → 수시, 동일 시간대 내 미완료 우선
    items.sort((a, b) {
      final slotCompare =
          a.scheduleEntry.slot.index.compareTo(b.scheduleEntry.slot.index);
      if (slotCompare != 0) return slotCompare;
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      return a.medication.name.compareTo(b.medication.name);
    });
    return items;
  }

  /// 원탭 투약 완료 처리 + 중복 투약 검증 + 재고 차감
  DoseCompletionResult completeDose({
    required String medicationId,
    required ScheduleSlot slot,
    required String loggedByNickname,
    InjectionSite? injectionSite,
    List<SymptomTag> symptomTags = const [],
    DateTime? administeredAt,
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

    final createdLog = repository.addDoseLog(
      DoseLog(
        id: '',
        medicationId: medicationId,
        loggedByNickname: loggedByNickname,
        administeredAt: timestamp,
        scheduleSlot: slot,
        injectionSite: resolvedSite,
        symptomTags: symptomTags,
      ),
    );

    final wasLowStock = inventoryService.isLowStock(medication);
    final updatedMedication = repository.updateMedication(
      inventoryService.deductStock(medication),
    );
    final isNowLowStock = inventoryService.isLowStock(updatedMedication);

    return DoseCompletionResult.success(
      log: createdLog,
      updatedMedication: updatedMedication,
      triggeredLowStockAlert: !wasLowStock && isNowLowStock,
    );
  }

  /// 3초 스낵바 실행 취소(Undo): 기록 삭제 및 차감된 재고 복원
  DoseUndoResult? undoDose(String logId) {
    final removed = repository.removeDoseLog(logId);
    if (removed == null) return null;

    final medication = repository.getMedicationById(removed.medicationId);
    if (medication == null) return null;

    final restored = repository.updateMedication(
      inventoryService.restoreStock(medication),
    );

    return DoseUndoResult(
      removedLog: removed,
      restoredMedication: restored,
    );
  }

  /// 새 약품 등록
  Medication registerMedication({
    required String petId,
    required String name,
    required MedicationType type,
    required double dosageAmount,
    required String dosageUnit,
    required double stockRemaining,
    required List<ScheduleEntry> scheduleTimes,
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
      ),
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
