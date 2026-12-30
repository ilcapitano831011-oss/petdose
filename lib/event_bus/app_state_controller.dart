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
    AppPreferencesRepository? preferencesRepository,
    HomeWidgetBridge? homeWidgetBridge,
    VetShareLinkService? vetShareLinkService,
  })  : _preferencesRepository =
            preferencesRepository ?? InMemoryPreferencesRepository(),
        _homeWidgetBridge = homeWidgetBridge ?? const HomeWidgetBridge(),
        _vetShareLinkService =
            vetShareLinkService ?? const VetShareLinkService() {
    _preferences = _preferencesRepository.load();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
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
      if (event is DoseCompletedEvent ||
          event is DoseUndoneEvent ||
          event is PetSwitchedEvent ||
          event is MedicationAddedEvent ||
          event is MedicationUpdatedEvent ||
          event is MedicationDeletedEvent ||
          event is FamilyRemoteSyncEvent) {
        unawaited(_syncHomeWidget());
      }
      notifyListeners();
    });
    _remoteSubscription = _repository.onRemoteChange.listen((_) {
      final refreshedPets = _repository.getPets();
      if (refreshedPets.isNotEmpty &&
          !refreshedPets.any((p) => p.id == _selectedPetId)) {
        _selectedPetId = refreshedPets.first.id;
      }
      _eventBus.publish(
        FamilyRemoteSyncEvent(summaryMessage: _repository.lastRemoteSyncSummary),
      );
    });
    // 앱 시작 시 오늘의 정기 투약 로컬 알림 & 홈 위젯 동기화
    unawaited(syncDailyReminders());
    unawaited(_syncHomeWidget());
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
  final AppPreferencesRepository _preferencesRepository;
  final HomeWidgetBridge _homeWidgetBridge;
  final VetShareLinkService _vetShareLinkService;
  late final StreamSubscription<AppEvent> _eventSubscription;
  late final StreamSubscription<void> _remoteSubscription;

  late String _selectedPetId;
  late DateTime _selectedDate;
  late AppPreferences _preferences;

  AppEventBus get eventBus => _eventBus;

  // --- 읽기 전용 상태 스냅샷 (View Layer 소비용) ---

  bool get isRealtimeConnected => _repository.isRealtimeConnected;

  // 온보딩 / 환경 설정 (다크모드 · 큰 글씨 · 바이탈 표시)
  AppPreferences get preferences => _preferences;
  bool get needsOnboarding => !_preferences.onboardingCompleted;
  bool get isDemoMode => _preferences.isDemoMode;
  AppThemePreference get themePreference => _preferences.themePreference;
  bool get largeTextMode => _preferences.largeTextMode;
  bool get showVitalCard => _preferences.showVitalCard;

  // 날짜 탐색 상태 (어제 / 오늘 / 지난 날짜 소급 확인)
  DateTime get selectedDate => _selectedDate;
  bool get isViewingToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  bool get canGoToNextDay => !isViewingToday;

  // Phase 4: 구독 / 권한 상태
  SubscriptionStatus get subscriptionStatus => _subscriptionService.status;
  bool get isPro => _subscriptionService.isPro;

  EntitlementDecision get addMedicationDecision =>
      _subscriptionService.checkCanAddMedication(selectedPetMedications.length);

  EntitlementDecision get exportPdfDecision =>
      _subscriptionService.checkCanExportPdf();

  EntitlementDecision get addPetDecision =>
      _subscriptionService.checkCanAddPet(pets.length);

  EntitlementDecision get inviteFamilyDecision =>
      _subscriptionService.checkCanInviteUnlimitedFamily(familyMembers.length);

  // Phase 3: 알림 상태
  bool get notificationsEnabled => _reminderService.isEnabled;
  int get scheduledReminderCount => _reminderService.scheduledCount;

  List<ScheduledReminderPreview> get reminderPreviews {
    final map = {
      for (final pet in pets) pet: _repository.getMedicationsForPet(pet.id),
    };
    return _reminderService.buildReminderPreviews(map);
  }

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
      _doseService.getScheduleForDate(selectedPet.id, date: _selectedDate);

  List<VitalRecord> get selectedPetVitals =>
      _repository.getVitalRecordsForPet(selectedPet.id);

  VitalRecord? getLatestVital(VitalType type) {
    for (final v in selectedPetVitals) {
      if (v.type == type) return v;
    }
    return null;
  }

  List<StockAlert> get lowStockAlerts =>
      _inventoryService.getLowStockAlerts(selectedPetMedications);

  VetReportSummary get reportSummary =>
      _reportService.build30DayReport(selectedPet.id);

  String buildVetShareText() =>
      _vetShareLinkService.buildReadableVetText(reportSummary);

  String buildVetShareUrl() =>
      _vetShareLinkService.buildReadOnlyShareUrl(reportSummary);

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

  void goToPreviousDay() {
    _selectedDate = _selectedDate.subtract(const Duration(days: 1));
    _eventBus.publish(DateChangedEvent(selectedDate: _selectedDate));
  }

  void goToNextDay() {
    if (!canGoToNextDay) return;
    final next = _selectedDate.add(const Duration(days: 1));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _selectedDate = next.isAfter(today) ? today : next;
    _eventBus.publish(DateChangedEvent(selectedDate: _selectedDate));
  }

  void goToToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_selectedDate == today) return;
    _selectedDate = today;
    _eventBus.publish(DateChangedEvent(selectedDate: _selectedDate));
  }

  void selectDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalized = DateTime(date.year, date.month, date.day);
    _selectedDate = normalized.isAfter(today) ? today : normalized;
    _eventBus.publish(DateChangedEvent(selectedDate: _selectedDate));
  }

  Future<void> completeOnboarding({
    required String nickname,
    required String petName,
    required PetSpecies species,
    required double weightKg,
    String? firstMedName,
    MedicationType firstMedType = MedicationType.pill,
    double firstMedDosage = 1.0,
    String? firstMedUnit,
    double firstMedStock = 30.0,
    List<ScheduleEntry>? firstMedSchedule,
  }) async {
    Medication? firstMed;
    if (firstMedName != null && firstMedName.trim().isNotEmpty) {
      firstMed = Medication(
        id: '',
        petId: '',
        name: firstMedName.trim(),
        type: firstMedType,
        dosageAmount: firstMedDosage > 0 ? firstMedDosage : 1.0,
        dosageUnit: (firstMedUnit == null || firstMedUnit.trim().isEmpty)
            ? firstMedType.defaultUnit
            : firstMedUnit.trim(),
        stockRemaining: firstMedStock >= 0 ? firstMedStock : 30.0,
        scheduleTimes: firstMedSchedule ??
            const [
              ScheduleEntry(slot: ScheduleSlot.morning, timeLabel: '08:00'),
              ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '20:00'),
            ],
      );
    }

    await _repository.initializeFreshWorkspace(
      nickname: nickname,
      firstPet: Pet(
        id: '',
        familyId: '',
        name: petName.trim().isEmpty ? '우리 아이' : petName.trim(),
        species: species,
        weightKg: weightKg > 0 ? weightKg : 5.0,
      ),
      firstMedication: firstMed,
    );

    final currentPets = _repository.getPets();
    if (currentPets.isNotEmpty) {
      _selectedPetId = currentPets.first.id;
    }
    goToToday();

    _preferences = _preferences.copyWith(
      onboardingCompleted: true,
      isDemoMode: false,
    );
    await _preferencesRepository.save(_preferences);
    _eventBus.publish(PreferencesUpdatedEvent(preferences: _preferences));
    unawaited(syncDailyReminders());
    unawaited(_syncHomeWidget());
  }

  Future<void> startDemoMode() async {
    _repository.loadDemoWorkspace();
    final currentPets = _repository.getPets();
    if (currentPets.isNotEmpty) {
      _selectedPetId = currentPets.first.id;
    }
    goToToday();
    _preferences = _preferences.copyWith(
      onboardingCompleted: true,
      isDemoMode: true,
    );
    await _preferencesRepository.save(_preferences);
    _eventBus.publish(PreferencesUpdatedEvent(preferences: _preferences));
    unawaited(syncDailyReminders());
    unawaited(_syncHomeWidget());
  }

  Future<void> reopenOnboarding() async {
    _preferences = _preferences.copyWith(onboardingCompleted: false);
    await _preferencesRepository.save(_preferences);
    _eventBus.publish(PreferencesUpdatedEvent(preferences: _preferences));
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    _preferences = _preferences.copyWith(themePreference: preference);
    await _preferencesRepository.save(_preferences);
    _eventBus.publish(PreferencesUpdatedEvent(preferences: _preferences));
  }

  Future<void> setLargeTextMode(bool enabled) async {
    _preferences = _preferences.copyWith(largeTextMode: enabled);
    await _preferencesRepository.save(_preferences);
    _eventBus.publish(PreferencesUpdatedEvent(preferences: _preferences));
  }

  Future<void> setShowVitalCard(bool show) async {
    _preferences = _preferences.copyWith(showVitalCard: show);
    await _preferencesRepository.save(_preferences);
    _eventBus.publish(PreferencesUpdatedEvent(preferences: _preferences));
  }

  Future<bool> linkSocialAccount(SocialAuthProvider provider) async {
    final ok = await _repository.linkSocialProvider(provider);
    if (!ok) return false;
    _preferences = _preferences.copyWith(
      linkedProvider: provider,
      linkedEmail: '${currentMember.nickname}@${provider.value}.linked',
    );
    await _preferencesRepository.save(_preferences);
    _eventBus.publish(SocialAccountLinkedEvent(provider: provider));
    _eventBus.publish(PreferencesUpdatedEvent(preferences: _preferences));
    return true;
  }

  VitalRecord addVitalRecord({
    required VitalType type,
    required double value,
    String? contextTag,
    String? memo,
    DateTime? recordedAt,
  }) {
    final trimmedMemo = memo?.trim();
    final created = _repository.addVitalRecord(
      VitalRecord(
        id: '',
        petId: selectedPet.id,
        type: type,
        value: value,
        loggedByNickname: currentMember.nickname,
        recordedAt: recordedAt ?? DateTime.now(),
        contextTag: contextTag,
        memo: (trimmedMemo != null && trimmedMemo.isNotEmpty)
            ? trimmedMemo
            : null,
      ),
    );
    _eventBus.publish(VitalRecordAddedEvent(record: created));
    return created;
  }

  void removeVitalRecord(String recordId) {
    final removed = _repository.removeVitalRecord(recordId);
    if (removed == null) return;
    _eventBus.publish(VitalRecordRemovedEvent(record: removed));
  }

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

  FamilyMember updateMyNickname(String nickname) {
    final updated = _repository.updateMemberNickname(nickname);
    _eventBus.publish(MemberNicknameUpdatedEvent(member: updated));
    return updated;
  }

  Pet registerPet({
    required String name,
    required PetSpecies species,
    required double weightKg,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('반려동물 이름을 입력해주세요.');
    }
    final created = _repository.addPet(
      Pet(
        id: '',
        familyId: family.id,
        name: trimmed,
        species: species,
        weightKg: weightKg > 0 ? weightKg : 5.0,
      ),
    );
    _selectedPetId = created.id;
    _eventBus.publish(PetAddedEvent(pet: created));
    unawaited(syncDailyReminders());
    return created;
  }

  Pet updateSelectedPetProfile({
    required String name,
    required PetSpecies species,
    required double weightKg,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('반려동물 이름을 입력해주세요.');
    }
    final updated = _repository.updatePet(
      selectedPet.copyWith(
        name: trimmed,
        species: species,
        weightKg: weightKg > 0 ? weightKg : selectedPet.weightKg,
      ),
    );
    _eventBus.publish(PetUpdatedEvent(pet: updated));
    unawaited(syncDailyReminders());
    return updated;
  }

  bool deletePet(String petId) {
    final removed = _repository.deletePet(petId);
    if (removed == null) return false;
    final remaining = _repository.getPets();
    if (remaining.isNotEmpty && _selectedPetId == petId) {
      _selectedPetId = remaining.first.id;
    }
    _eventBus.publish(PetDeletedEvent(pet: removed));
    unawaited(syncDailyReminders());
    return true;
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
    double? actualDosage,
    DateTime? administeredAt,
    String? memo,
  }) {
    final resolvedTimestamp = administeredAt ?? _defaultTimestampForSelectedDate(slot);
    final result = _doseService.completeDose(
      medicationId: medicationId,
      slot: slot,
      loggedByNickname: currentMember.nickname,
      injectionSite: injectionSite,
      symptomTags: symptomTags,
      administeredAt: resolvedTimestamp,
      actualDosage: actualDosage,
      memo: memo,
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
    RecurrenceType recurrenceType = RecurrenceType.daily,
    int intervalDays = 1,
    List<int> weekdays = const [1, 2, 3, 4, 5, 6, 7],
    DateTime? startDate,
  }) {
    final created = _doseService.registerMedication(
      petId: selectedPet.id,
      name: name,
      type: type,
      dosageAmount: dosageAmount,
      dosageUnit: dosageUnit,
      stockRemaining: stockRemaining,
      scheduleTimes: scheduleTimes,
      recurrenceType: recurrenceType,
      intervalDays: intervalDays,
      weekdays: weekdays,
      startDate: startDate,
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
    final updated = _doseService.updateMedication(
      medicationId: medicationId,
      name: name,
      type: type,
      dosageAmount: dosageAmount,
      dosageUnit: dosageUnit,
      stockRemaining: stockRemaining,
      scheduleTimes: scheduleTimes,
      recurrenceType: recurrenceType,
      intervalDays: intervalDays,
      weekdays: weekdays,
      startDate: startDate,
    );
    _eventBus.publish(MedicationUpdatedEvent(medication: updated));
    unawaited(syncDailyReminders());
    return updated;
  }

  bool deleteMedication(String medicationId) {
    final removed = _doseService.deleteMedication(medicationId);
    if (removed == null) return false;
    _eventBus.publish(MedicationDeletedEvent(medication: removed));
    unawaited(syncDailyReminders());
    return true;
  }

  Medication? refillMedicationStock({
    required String medicationId,
    required double addedAmount,
  }) {
    final updated = _doseService.refillMedicationStock(
      medicationId: medicationId,
      addedAmount: addedAmount,
    );
    if (updated == null) return null;
    _eventBus.publish(
      MedicationRefilledEvent(
        medication: updated,
        addedAmount: addedAmount,
      ),
    );
    return updated;
  }

  ObservationNote addObservationNote(SymptomTag tag, {String? memo}) {
    final trimmedMemo = memo?.trim();
    final note = _repository.addObservationNote(
      ObservationNote(
        id: '',
        petId: selectedPet.id,
        tag: tag,
        loggedByNickname: currentMember.nickname,
        recordedAt: DateTime.now(),
        memo: (trimmedMemo != null && trimmedMemo.isNotEmpty)
            ? trimmedMemo
            : null,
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
    final petMedications = {
      for (final pet in pets) pet: _repository.getMedicationsForPet(pet.id),
    };
    final count = await _reminderService.syncAllPetReminders(petMedications);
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

  DateTime _defaultTimestampForSelectedDate(ScheduleSlot slot) {
    final now = DateTime.now();
    if (isViewingToday) return now;
    final (hour, minute) = ReminderService.parseTimeLabel(
      slot.defaultTimeLabel,
      slot,
    );
    return DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      hour,
      minute,
    );
  }

  Future<void> _syncHomeWidget() async {
    if (pets.isEmpty) return;
    final pet = selectedPet;
    final schedule = _doseService.getTodaySchedule(pet.id);
    final scheduled =
        schedule.where((i) => i.scheduleEntry.slot.isScheduled).toList();
    final completed = scheduled.where((i) => i.isCompleted).length;
    final pending = scheduled.where((i) => !i.isCompleted).toList();
    final nextText = pending.isEmpty
        ? '오늘 예정된 투약을 모두 완료했어요!'
        : '${pending.first.scheduleEntry.timeLabel} · ${pending.first.medication.name}';
    await _homeWidgetBridge.syncTodaySummary(
      petName: pet.name,
      completedCount: completed,
      totalCount: scheduled.length,
      nextDoseSummary: nextText,
    );
  }

  @override
  void dispose() {
    _eventSubscription.cancel();
    _remoteSubscription.cancel();
    super.dispose();
  }
}
