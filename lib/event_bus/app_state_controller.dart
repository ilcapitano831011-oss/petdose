import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/core.dart';
import '../data/data.dart';
import 'app_events.dart';
import 'event_bus.dart';

/// [EventBus Layer] Core 서비스 실행 및 EventBus 발행을 담당하고
/// View Layer에 읽기 전용 상태 스냅샷을 제공하는 단방향 컨트롤러.
class AppStateController extends ChangeNotifier {
  AppStateController({
    required this._repository,
    required this._doseService,
    required this._inventoryService,
    required this._injectionSiteService,
    required this._reportService,
    required this._eventBus,
  }) {
    final pets = _repository.getPets();
    _selectedPetId = pets.isNotEmpty ? pets.first.id : '';
    _eventSubscription = _eventBus.stream.listen((_) {
      notifyListeners();
    });
    _remoteSubscription = _repository.onRemoteChange.listen((_) {
      final refreshedPets = _repository.getPets();
      if (refreshedPets.isNotEmpty &&
          !refreshedPets.any((p) => p.id == _selectedPetId)) {
        _selectedPetId = refreshedPets.first.id;
      }
      _eventBus.publish(FamilyRemoteSyncEvent());
    });
  }

  final PetDoseRepository _repository;
  final DoseService _doseService;
  final InventoryService _inventoryService;
  final InjectionSiteService _injectionSiteService;
  final ReportService _reportService;
  final AppEventBus _eventBus;
  late final StreamSubscription<AppEvent> _eventSubscription;
  late final StreamSubscription<void> _remoteSubscription;

  late String _selectedPetId;

  AppEventBus get eventBus => _eventBus;

  // --- 읽기 전용 상태 스냅샷 (View Layer 소비용) ---

  bool get isRealtimeConnected => _repository.isRealtimeConnected;

  Family get family => _repository.getFamily();
  List<FamilyMember> get familyMembers => _repository.getFamilyMembers();
  FamilyMember get currentMember => _repository.getCurrentMember();

  List<Pet> get pets => _repository.getPets();

  Pet get selectedPet {
    final found = _repository.getPetById(_selectedPetId);
    return found ?? _repository.getPets().first;
  }

  Set<InjectionSite> get selectedPetAvoidedSites =>
      selectedPet.avoidedSites.toSet();

  List<Medication> get selectedPetMedications =>
      _repository.getMedicationsForPet(selectedPet.id);

  List<Medication> get injectableMedications => selectedPetMedications
      .where((m) => m.type.requiresInjectionSite)
      .toList();

  List<TodayDoseItem> get todaySchedule =>
      _doseService.getTodaySchedule(selectedPet.id);

  List<StockAlert> get lowStockAlerts =>
      _inventoryService.getLowStockAlerts(selectedPetMedications);

  VetReportSummary get reportSummary =>
      _reportService.build30DayReport(selectedPet.id);

  /// 특정 주사/수액 약품의 최근 투약 로그 (최신순)
  List<DoseLog> getInjectionLogsForMedication(String medicationId) {
    return _repository
        .getDoseLogsForMedication(medicationId)
        .where((log) => log.injectionSite != null)
        .toList();
  }

  /// 특정 주사/수액 약품의 다음 추천 부위 (피하기 부위 자동 제외)
  InjectionSite getRecommendedSiteForMedication(String medicationId) {
    final logs = _repository.getDoseLogsForMedication(medicationId);
    final latest = _injectionSiteService.findLatestInjectionLog(logs);
    return _injectionSiteService.recommendNextSite(
      latest?.injectionSite,
      avoidedSites: selectedPetAvoidedSites,
    );
  }

  /// 특정 주사/수액 약품의 직전 주사 부위
  DoseLog? getLatestInjectionLogForMedication(String medicationId) {
    final logs = _repository.getDoseLogsForMedication(medicationId);
    return _injectionSiteService.findLatestInjectionLog(logs);
  }

  /// 오늘 정기 투약 진행 요약 (완료 수 / 전체 정기 수)
  (int completed, int total) get todayScheduledProgress {
    final scheduled = todaySchedule
        .where((item) => item.scheduleEntry.slot.isScheduled)
        .toList();
    final completed = scheduled.where((item) => item.isCompleted).length;
    return (completed, scheduled.length);
  }

  // --- 사용자 액션 (View → Controller → Core → EventBus) ---

  void selectPet(String petId) {
    if (_selectedPetId == petId) return;
    final pet = _repository.getPetById(petId);
    if (pet == null) return;
    _selectedPetId = petId;
    _eventBus.publish(PetSwitchedEvent(pet: pet));
  }

  void switchCurrentMember(String memberId) {
    _repository.setCurrentMember(memberId);
    _eventBus.publish(
      CurrentMemberSwitchedEvent(member: _repository.getCurrentMember()),
    );
  }

  /// 새 가족 그룹 생성 (6자리 초대 코드 발급)
  Future<Family> createNewFamily({required String nickname}) async {
    final created = await _repository.createFamily(nickname: nickname);
    final currentPets = _repository.getPets();
    if (currentPets.isNotEmpty) {
      _selectedPetId = currentPets.first.id;
    }
    _eventBus.publish(
      FamilyJoinedEvent(
        family: created,
        member: _repository.getCurrentMember(),
        isNewFamily: true,
      ),
    );
    return created;
  }

  /// 6자리 초대 코드로 가족 그룹 합류
  Future<bool> joinFamilyByCode({
    required String inviteCode,
    required String nickname,
  }) async {
    final joined = await _repository.joinFamilyByCode(
      inviteCode: inviteCode,
      nickname: nickname,
    );
    if (joined == null) return false;
    final currentPets = _repository.getPets();
    if (currentPets.isNotEmpty) {
      _selectedPetId = currentPets.first.id;
    }
    _eventBus.publish(
      FamilyJoinedEvent(
        family: joined,
        member: _repository.getCurrentMember(),
        isNewFamily: false,
      ),
    );
    return true;
  }

  /// 주사 부위 '부음/피하기' 토글 (활성 시 다음 자동 추천에서 해당 부위 제외)
  void toggleAvoidedSite(InjectionSite site) {
    final pet = selectedPet;
    final nextSet = pet.avoidedSites.toSet();
    final bool isNowAvoided;
    if (nextSet.contains(site)) {
      nextSet.remove(site);
      isNowAvoided = false;
    } else {
      nextSet.add(site);
      isNowAvoided = true;
    }
    final updated = _repository.updatePet(
      pet.copyWith(avoidedSites: nextSet.toList()),
    );
    _eventBus.publish(
      AvoidedSiteToggledEvent(
        pet: updated,
        site: site,
        isAvoided: isNowAvoided,
      ),
    );
  }

  /// 원탭 투약 완료 실행
  DoseCompletionResult completeDose({
    required String medicationId,
    required ScheduleSlot slot,
    InjectionSite? injectionSite,
    List<SymptomTag> symptomTags = const [],
  }) {
    final result = _doseService.completeDose(
      medicationId: medicationId,
      slot: slot,
      loggedByNickname: currentMember.nickname,
      injectionSite: injectionSite,
      symptomTags: symptomTags,
    );

    if (result.isDuplicateBlocked) {
      final med = _repository.getMedicationById(medicationId);
      if (med != null && result.existingLog != null) {
        _eventBus.publish(
          DuplicateDoseBlockedEvent(
            medication: med,
            existingLog: result.existingLog!,
          ),
        );
      }
      return result;
    }

    final log = result.log!;
    final updatedMed = result.updatedMedication!;
    _eventBus.publish(
      DoseCompletedEvent(
        log: log,
        medication: updatedMed,
      ),
    );

    if (result.triggeredLowStockAlert) {
      final days = _inventoryService.calculateDaysRemaining(updatedMed) ??
          _inventoryService.calculateDosesRemaining(updatedMed).toDouble();
      _eventBus.publish(
        LowStockAlertEvent(
          alert: StockAlert(
            medication: updatedMed,
            daysRemaining: days,
            dosesRemaining: _inventoryService.calculateDosesRemaining(updatedMed),
          ),
        ),
      );
    }

    return result;
  }

  /// 주사 부위 맵에서 빠른 주사 기록 (오늘 미완료 슬롯이 있으면 해당 슬롯으로, 없으면 수시 기록)
  DoseCompletionResult recordQuickInjection({
    required String medicationId,
    required InjectionSite site,
  }) {
    final matchingPending = todaySchedule.where(
      (item) => item.medication.id == medicationId && !item.isCompleted,
    );
    final targetSlot = matchingPending.isNotEmpty
        ? matchingPending.first.scheduleEntry.slot
        : ScheduleSlot.prn;

    return completeDose(
      medicationId: medicationId,
      slot: targetSlot,
      injectionSite: site,
    );
  }

  /// 3초 스낵바 실행 취소(Undo)
  void undoDose(String logId) {
    final result = _doseService.undoDose(logId);
    if (result == null) return;
    _eventBus.publish(
      DoseUndoneEvent(
        removedLog: result.removedLog,
        restoredMedication: result.restoredMedication,
      ),
    );
  }

  /// 새 약품 등록
  Medication registerMedication({
    required String name,
    required MedicationType type,
    required double dosageAmount,
    required String dosageUnit,
    required double stockRemaining,
    required List<ScheduleEntry> scheduleTimes,
  }) {
    final created = _doseService.registerMedication(
      petId: selectedPet.id,
      name: name,
      type: type,
      dosageAmount: dosageAmount,
      dosageUnit: dosageUnit,
      stockRemaining: stockRemaining,
      scheduleTimes: scheduleTimes,
    );
    _eventBus.publish(MedicationAddedEvent(medication: created));

    if (_inventoryService.isLowStock(created)) {
      final days = _inventoryService.calculateDaysRemaining(created) ??
          _inventoryService.calculateDosesRemaining(created).toDouble();
      _eventBus.publish(
        LowStockAlertEvent(
          alert: StockAlert(
            medication: created,
            daysRemaining: days,
            dosesRemaining: _inventoryService.calculateDosesRemaining(created),
          ),
        ),
      );
    }
    return created;
  }

  /// 원탭 특이사항(증상) 메모 추가
  ObservationNote addObservationNote(SymptomTag tag) {
    final note = _repository.addObservationNote(
      ObservationNote(
        id: '',
        petId: selectedPet.id,
        tag: tag,
        loggedByNickname: currentMember.nickname,
        recordedAt: DateTime.now(),
      ),
    );
    _eventBus.publish(ObservationNoteAddedEvent(note: note));
    return note;
  }

  /// 특이사항 메모 삭제 (Undo 지원)
  void removeObservationNote(String noteId) {
    final removed = _repository.removeObservationNote(noteId);
    if (removed == null) return;
    _eventBus.publish(ObservationNoteRemovedEvent(note: removed));
  }

  @override
  void dispose() {
    _eventSubscription.cancel();
    _remoteSubscription.cancel();
    super.dispose();
  }
}
