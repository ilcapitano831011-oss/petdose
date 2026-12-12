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
    required this._subscriptionService,
    required this._reminderService,
    required this._pdfReportService,
    required this._eventBus,
  }) {
    final pets = _repository.getPets();
    _selectedPetId = pets.isNotEmpty ? pets.first.id : '';
    _eventSubscription = _eventBus.stream.listen((event) {
      // Phase 3: 재고 3일 치 이하 이벤트 발생 시 자동으로 로컬 경고 푸시 예약/발송
      if (event is LowStockAlertEvent) {
        unawaited(
          _reminderService.notifyLowStock(
            pet: selectedPet,
            alert: event.alert,
          ),
        );
      }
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
    // 앱 시작 시 오늘의 정기 투약 로컬 알림 동기화
    unawaited(syncDailyReminders());
  }

  final PetDoseRepository _repository;
  final DoseService _doseService;
  final InventoryService _inventoryService;
  final InjectionSiteService _injectionSiteService;
  final ReportService _reportService;
  final SubscriptionService _subscriptionService;
  final ReminderService _reminderService;
  final PdfReportService _pdfReportService;
  final AppEventBus _eventBus;
  late final StreamSubscription<AppEvent> _eventSubscription;
  late final StreamSubscription<void> _remoteSubscription;

  late String _selectedPetId;

  AppEventBus get eventBus => _eventBus;

  // --- 읽기 전용 상태 스냅샷 (View Layer 소비용) ---

  bool get isRealtimeConnected => _repository.isRealtimeConnected;

  // Phase 4: 구독 / 권한 상태
  SubscriptionStatus get subscriptionStatus => _subscriptionService.status;
  bool get isPro => _subscriptionService.isPro;

  EntitlementDecision get addMedicationDecision =>
      _subscriptionService.checkCanAddMedication(selectedPetMedications.length);

  EntitlementDecision get exportPdfDecision =>
      _subscriptionService.checkCanExportPdf();

  EntitlementDecision get addPetDecision =>
      _subscriptionService.checkCanAddPet(pets.length);

  // Phase 3: 알림 상태
  bool get notificationsEnabled => _reminderService.isEnabled;
  int get scheduledReminderCount => _reminderService.scheduledCount;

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

  List<DoseLog> getInjectionLogsForMedication(String medicationId) {
    return _repository
        .getDoseLogsForMedication(medicationId)
        .where((log) => log.injectionSite != null)
        .toList();
  }

  InjectionSite getRecommendedSiteForMedication(String medicationId) {
    final logs = _repository.getDoseLogsForMedication(medicationId);
    final latest = _injectionSiteService.findLatestInjectionLog(logs);
    return _injectionSiteService.recommendNextSite(
      latest?.injectionSite,
      avoidedSites: selectedPetAvoidedSites,
    );
  }

  DoseLog? getLatestInjectionLogForMedication(String medicationId) {
    final logs = _repository.getDoseLogsForMedication(medicationId);
    return _injectionSiteService.findLatestInjectionLog(logs);
  }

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
    unawaited(syncDailyReminders());
  }

  void switchCurrentMember(String memberId) {
    _repository.setCurrentMember(memberId);
    _eventBus.publish(
      CurrentMemberSwitchedEvent(member: _repository.getCurrentMember()),
    );
  }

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
    unawaited(syncDailyReminders());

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

  void removeObservationNote(String noteId) {
    final removed = _repository.removeObservationNote(noteId);
    if (removed == null) return;
    _eventBus.publish(ObservationNoteRemovedEvent(note: removed));
  }

  // --- Phase 3: 로컬 알림 & 실제 1페이지 PDF 내보내기 ---

  Future<void> syncDailyReminders() async {
    final count = await _reminderService.syncDailyReminders(
      pet: selectedPet,
      medications: selectedPetMedications,
    );
    _eventBus.publish(
      RemindersUpdatedEvent(
        isEnabled: _reminderService.isEnabled,
        scheduledCount: count,
      ),
    );
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    await _reminderService.setEnabled(enabled);
    await syncDailyReminders();
  }

  Future<void> sendTestReminder() async {
    await _reminderService.sendTestReminder(selectedPet);
  }

  Future<void> exportVetReportPdf() async {
    final summary = reportSummary;
    await _pdfReportService.exportAndShare(summary);
    _eventBus.publish(PdfExportedEvent(petName: summary.pet.name));
  }

  // --- Phase 4: RevenueCat 구독 결제 / 복원 ---

  Future<SubscriptionStatus> purchasePlan(SubscriptionPlan plan) async {
    final status = await _subscriptionService.purchasePlan(plan);
    _eventBus.publish(SubscriptionChangedEvent(status: status));
    return status;
  }

  Future<SubscriptionStatus> restorePurchases() async {
    final status = await _subscriptionService.restorePurchases();
    _eventBus.publish(SubscriptionChangedEvent(status: status));
    return status;
  }

  Future<SubscriptionStatus> resetToFree() async {
    final status = await _subscriptionService.resetToFree();
    _eventBus.publish(SubscriptionChangedEvent(status: status));
    return status;
  }

  @override
  void dispose() {
    _eventSubscription.cancel();
    _remoteSubscription.cancel();
    super.dispose();
  }
}
