import 'dart:convert';

import '../models/models.dart';
import 'pet_dose_repository.dart';

/// Phase 1 프로토타입용 인메모리 Mock 저장소.
/// 당뇨·심장병 노령견(초코)과 만성신부전 노령묘(나비)의 30일 시나리오 데이터를 포함한다.
class MockPetDoseRepository implements PetDoseRepository {
  MockPetDoseRepository({DateTime? referenceNow})
      : _now = referenceNow ?? DateTime.now() {
    _seedInitialData();
  }

  final DateTime _now;
  late Family _family;
  late List<FamilyMember> _members;
  late String _currentMemberId;
  late List<Pet> _pets;
  late List<Medication> _medications;
  late List<DoseLog> _doseLogs;
  late List<ObservationNote> _observationNotes;
  late List<VitalRecord> _vitalRecords;
  int _idCounter = 1000;

  String nextId(String prefix) => '${prefix}_${_idCounter++}';

  void _seedInitialData() {
    _family = Family(
      id: 'fam_001',
      inviteCode: 'PD4829',
      createdAt: _now.subtract(const Duration(days: 60)),
    );

    _members = const [
      FamilyMember(
        id: 'mem_mom',
        familyId: 'fam_001',
        userId: 'user_mom',
        nickname: '엄마',
      ),
      FamilyMember(
        id: 'mem_dad',
        familyId: 'fam_001',
        userId: 'user_dad',
        nickname: '아빠',
      ),
      FamilyMember(
        id: 'mem_sis',
        familyId: 'fam_001',
        userId: 'user_sis',
        nickname: '언니',
      ),
    ];
    _currentMemberId = 'mem_mom';

    _pets = const [
      Pet(
        id: 'pet_choco',
        familyId: 'fam_001',
        name: '초코',
        species: PetSpecies.dog,
        weightKg: 5.4,
      ),
      Pet(
        id: 'pet_nabi',
        familyId: 'fam_001',
        name: '나비',
        species: PetSpecies.cat,
        weightKg: 3.8,
      ),
    ];

    _medications = const [
      // 초코 (강아지: 당뇨 + 심장병)
      Medication(
        id: 'med_insulin',
        petId: 'pet_choco',
        name: '캐닌슐린 (인슐린)',
        type: MedicationType.injection,
        dosageAmount: 2.5,
        dosageUnit: 'IU',
        stockRemaining: 12.5, // 하루 5 IU → 2.5일 치 (3일 이하 경고 배지 노출!)
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.morning, timeLabel: '08:00'),
          ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '20:00'),
        ],
      ),
      Medication(
        id: 'med_vetmedin',
        petId: 'pet_choco',
        name: '베트메딘 (심장약)',
        type: MedicationType.pill,
        dosageAmount: 1.0,
        dosageUnit: '정',
        stockRemaining: 24.0, // 하루 2정 → 12일 치
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.morning, timeLabel: '08:00'),
          ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '20:00'),
        ],
      ),
      Medication(
        id: 'med_furosemide',
        petId: 'pet_choco',
        name: '이뇨제 (푸로세미드)',
        type: MedicationType.pill,
        dosageAmount: 0.5,
        dosageUnit: '정',
        stockRemaining: 2.0, // 하루 0.5정 → 4일 치 (오늘 완료 시 3일 치로 진입)
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.noon, timeLabel: '13:00'),
        ],
      ),
      Medication(
        id: 'med_cerenia',
        petId: 'pet_choco',
        name: '세레니아 (구토 억제)',
        type: MedicationType.pill,
        dosageAmount: 0.5,
        dosageUnit: '정',
        stockRemaining: 6.0,
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.prn, timeLabel: '필요 시'),
        ],
      ),

      // 나비 (고양이: 만성 신부전)
      Medication(
        id: 'med_hartmann',
        petId: 'pet_nabi',
        name: '하트만 피하수액',
        type: MedicationType.fluid,
        dosageAmount: 100.0,
        dosageUnit: 'ml',
        stockRemaining: 500.0, // 하루 200ml → 2.5일 치 (3일 이하 경고 배지 노출!)
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.morning, timeLabel: '09:00'),
          ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '21:00'),
        ],
      ),
      Medication(
        id: 'med_azodyl',
        petId: 'pet_nabi',
        name: '아조딜 (신장 보조제)',
        type: MedicationType.pill,
        dosageAmount: 1.0,
        dosageUnit: '캡슐',
        stockRemaining: 32.0, // 16일 치
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.morning, timeLabel: '08:30'),
          ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '20:30'),
        ],
      ),
      Medication(
        id: 'med_semintra',
        petId: 'pet_nabi',
        name: '세민트라 (단백뇨)',
        type: MedicationType.pill,
        dosageAmount: 1.0,
        dosageUnit: 'ml',
        stockRemaining: 18.0, // 18일 치
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '21:00'),
        ],
      ),
    ];

    _doseLogs = [];
    _observationNotes = [];
    _vitalRecords = [];

    final today = DateTime(_now.year, _now.month, _now.day);
    final siteRotation = [
      InjectionSite.leftShoulder,
      InjectionSite.rightShoulder,
      InjectionSite.leftBack,
      InjectionSite.rightBack,
    ];
    final nicknames = ['엄마', '아빠', '언니'];

    // 최근 29일치(어제까지) 현실적인 투약 이력 생성 (약 93% 이행률)
    int chocoSiteIdx = 0;
    int nabiSiteIdx = 1;
    for (int daysAgo = 29; daysAgo >= 1; daysAgo--) {
      final date = today.subtract(Duration(days: daysAgo));
      final giverMorning = nicknames[daysAgo % nicknames.length];
      final giverEvening = nicknames[(daysAgo + 1) % nicknames.length];

      // 초코 - 인슐린 (아침/저녁)
      _doseLogs.add(
        DoseLog(
          id: 'seed_ins_m_$daysAgo',
          medicationId: 'med_insulin',
          loggedByNickname: giverMorning,
          administeredAt: DateTime(date.year, date.month, date.day, 8, 5),
          scheduleSlot: ScheduleSlot.morning,
          injectionSite: siteRotation[chocoSiteIdx++ % siteRotation.length],
        ),
      );
      if (daysAgo != 14 && daysAgo != 25) {
        _doseLogs.add(
          DoseLog(
            id: 'seed_ins_e_$daysAgo',
            medicationId: 'med_insulin',
            loggedByNickname: giverEvening,
            administeredAt: DateTime(date.year, date.month, date.day, 20, 8),
            scheduleSlot: ScheduleSlot.evening,
            injectionSite: siteRotation[chocoSiteIdx++ % siteRotation.length],
          ),
        );
      }

      // 초코 - 베트메딘 (아침/저녁)
      _doseLogs.add(
        DoseLog(
          id: 'seed_vet_m_$daysAgo',
          medicationId: 'med_vetmedin',
          loggedByNickname: giverMorning,
          administeredAt: DateTime(date.year, date.month, date.day, 8, 10),
          scheduleSlot: ScheduleSlot.morning,
        ),
      );
      if (daysAgo != 9) {
        _doseLogs.add(
          DoseLog(
            id: 'seed_vet_e_$daysAgo',
            medicationId: 'med_vetmedin',
            loggedByNickname: giverEvening,
            administeredAt: DateTime(date.year, date.month, date.day, 20, 15),
            scheduleSlot: ScheduleSlot.evening,
          ),
        );
      }

      // 초코 - 이뇨제 (점심)
      if (daysAgo != 6 && daysAgo != 19 && daysAgo != 27) {
        _doseLogs.add(
          DoseLog(
            id: 'seed_fur_n_$daysAgo',
            medicationId: 'med_furosemide',
            loggedByNickname: nicknames[(daysAgo + 2) % nicknames.length],
            administeredAt: DateTime(date.year, date.month, date.day, 13, 12),
            scheduleSlot: ScheduleSlot.noon,
          ),
        );
      }

      // 나비 - 하트만 피하수액 (아침/저녁)
      _doseLogs.add(
        DoseLog(
          id: 'seed_har_m_$daysAgo',
          medicationId: 'med_hartmann',
          loggedByNickname: giverMorning,
          administeredAt: DateTime(date.year, date.month, date.day, 9, 10),
          scheduleSlot: ScheduleSlot.morning,
          injectionSite: siteRotation[nabiSiteIdx++ % siteRotation.length],
        ),
      );
      if (daysAgo != 11 && daysAgo != 22) {
        _doseLogs.add(
          DoseLog(
            id: 'seed_har_e_$daysAgo',
            medicationId: 'med_hartmann',
            loggedByNickname: giverEvening,
            administeredAt: DateTime(date.year, date.month, date.day, 21, 5),
            scheduleSlot: ScheduleSlot.evening,
            injectionSite: siteRotation[nabiSiteIdx++ % siteRotation.length],
          ),
        );
      }

      // 나비 - 아조딜 (아침/저녁)
      _doseLogs.add(
        DoseLog(
          id: 'seed_azo_m_$daysAgo',
          medicationId: 'med_azodyl',
          loggedByNickname: giverMorning,
          administeredAt: DateTime(date.year, date.month, date.day, 8, 35),
          scheduleSlot: ScheduleSlot.morning,
        ),
      );
      if (daysAgo != 16) {
        _doseLogs.add(
          DoseLog(
            id: 'seed_azo_e_$daysAgo',
            medicationId: 'med_azodyl',
            loggedByNickname: giverEvening,
            administeredAt: DateTime(date.year, date.month, date.day, 20, 40),
            scheduleSlot: ScheduleSlot.evening,
          ),
        );
      }

      // 나비 - 세민트라 (저녁)
      if (daysAgo != 4 && daysAgo != 20) {
        _doseLogs.add(
          DoseLog(
            id: 'seed_sem_e_$daysAgo',
            medicationId: 'med_semintra',
            loggedByNickname: giverEvening,
            administeredAt: DateTime(date.year, date.month, date.day, 21, 15),
            scheduleSlot: ScheduleSlot.evening,
          ),
        );
      }
    }

    // 오늘 아침 가족이 이미 투약 완료한 항목 (실시간 가족 공유 & 중복 투약 방지 체감용)
    _doseLogs.add(
      DoseLog(
        id: 'seed_today_vet_m',
        medicationId: 'med_vetmedin',
        loggedByNickname: '아빠',
        administeredAt: DateTime(today.year, today.month, today.day, 8, 12),
        scheduleSlot: ScheduleSlot.morning,
      ),
    );
    _doseLogs.add(
      DoseLog(
        id: 'seed_today_azo_m',
        medicationId: 'med_azodyl',
        loggedByNickname: '아빠',
        administeredAt: DateTime(today.year, today.month, today.day, 8, 34),
        scheduleSlot: ScheduleSlot.morning,
      ),
    );

    // 최근 30일 특이사항 원탭 메모 기록
    _observationNotes.addAll([
      ObservationNote(
        id: 'obs_1',
        petId: 'pet_choco',
        tag: SymptomTag.polydipsia,
        loggedByNickname: '엄마',
        recordedAt: today.subtract(const Duration(days: 2)).add(
              const Duration(hours: 19, minutes: 20),
            ),
      ),
      ObservationNote(
        id: 'obs_2',
        petId: 'pet_choco',
        tag: SymptomTag.poorAppetite,
        loggedByNickname: '아빠',
        recordedAt: today.subtract(const Duration(days: 5)).add(
              const Duration(hours: 8, minutes: 45),
            ),
      ),
      ObservationNote(
        id: 'obs_3',
        petId: 'pet_choco',
        tag: SymptomTag.coughing,
        loggedByNickname: '언니',
        recordedAt: today.subtract(const Duration(days: 9)).add(
              const Duration(hours: 22, minutes: 10),
            ),
      ),
      ObservationNote(
        id: 'obs_4',
        petId: 'pet_choco',
        tag: SymptomTag.vomiting,
        loggedByNickname: '엄마',
        recordedAt: today.subtract(const Duration(days: 14)).add(
              const Duration(hours: 7, minutes: 30),
            ),
      ),
      ObservationNote(
        id: 'obs_5',
        petId: 'pet_nabi',
        tag: SymptomTag.poorAppetite,
        loggedByNickname: '엄마',
        recordedAt: today.subtract(const Duration(days: 3)).add(
              const Duration(hours: 18, minutes: 15),
            ),
      ),
      ObservationNote(
        id: 'obs_6',
        petId: 'pet_nabi',
        tag: SymptomTag.vomiting,
        loggedByNickname: '아빠',
        recordedAt: today.subtract(const Duration(days: 10)).add(
              const Duration(hours: 6, minutes: 50),
            ),
        memo: '아침 공복에 노란 위액 소량 구토',
      ),
    ]);

    // 핵심 바이탈 샘플 기록 (당뇨 혈당 · 심장병 안정 시 호흡수 · 체중)
    _vitalRecords.addAll([
      VitalRecord(
        id: 'vit_1',
        petId: 'pet_choco',
        type: VitalType.bloodGlucose,
        value: 168,
        loggedByNickname: '엄마',
        recordedAt: today.subtract(const Duration(days: 1)).add(
              const Duration(hours: 7, minutes: 50),
            ),
        contextTag: '인슐린 전',
      ),
      VitalRecord(
        id: 'vit_2',
        petId: 'pet_choco',
        type: VitalType.respiratoryRate,
        value: 22,
        loggedByNickname: '아빠',
        recordedAt: today.subtract(const Duration(days: 1)).add(
              const Duration(hours: 22, minutes: 30),
            ),
        contextTag: '수면 중',
      ),
      VitalRecord(
        id: 'vit_3',
        petId: 'pet_choco',
        type: VitalType.weight,
        value: 5.4,
        loggedByNickname: '엄마',
        recordedAt: today.subtract(const Duration(days: 3)),
      ),
      VitalRecord(
        id: 'vit_4',
        petId: 'pet_nabi',
        type: VitalType.weight,
        value: 3.8,
        loggedByNickname: '엄마',
        recordedAt: today.subtract(const Duration(days: 2)),
      ),
    ]);
  }

  @override
  bool get isRealtimeConnected => false;

  @override
  Stream<void> get onRemoteChange => const Stream<void>.empty();

  @override
  String? get lastRemoteSyncSummary => null;

  @override
  Future<void> initializeFreshWorkspace({
    required String nickname,
    required Pet firstPet,
    Medication? firstMedication,
  }) async {
    final trimmedNick = nickname.trim().isEmpty ? '보호자' : nickname.trim();
    final famId = nextId('fam');
    _family = Family(
      id: famId,
      inviteCode: _generate6CharCode(),
      createdAt: DateTime.now(),
    );
    final member = FamilyMember(
      id: nextId('mem'),
      familyId: famId,
      userId: nextId('user'),
      nickname: trimmedNick,
    );
    _members = [member];
    _currentMemberId = member.id;

    final createdPet = firstPet.copyWith(
      id: firstPet.id.isEmpty ? nextId('pet') : firstPet.id,
      familyId: famId,
    );
    _pets = [createdPet];
    _medications = [];
    if (firstMedication != null) {
      _medications = [
        firstMedication.copyWith(
          id: firstMedication.id.isEmpty ? nextId('med') : firstMedication.id,
          petId: createdPet.id,
        ),
      ];
    }
    _doseLogs = [];
    _observationNotes = [];
    _vitalRecords = [
      VitalRecord(
        id: nextId('vit'),
        petId: createdPet.id,
        type: VitalType.weight,
        value: createdPet.weightKg,
        loggedByNickname: trimmedNick,
        recordedAt: DateTime.now(),
      ),
    ];
    onDataChanged();
  }

  @override
  void loadDemoWorkspace() {
    _seedInitialData();
    onDataChanged();
  }

  @override
  Future<bool> linkSocialProvider(SocialAuthProvider provider) async {
    return true;
  }

  @override
  Family getFamily() => _family;

  @override
  List<FamilyMember> getFamilyMembers() => List.unmodifiable(_members);

  @override
  FamilyMember getCurrentMember() {
    return _members.firstWhere(
      (m) => m.id == _currentMemberId,
      orElse: () => _members.first,
    );
  }

  @override
  void setCurrentMember(String memberId) {
    if (_members.any((m) => m.id == memberId)) {
      _currentMemberId = memberId;
      onDataChanged();
    }
  }

  @override
  FamilyMember updateMemberNickname(String nickname) {
    final trimmed = nickname.trim();
    final current = getCurrentMember();
    if (trimmed.isEmpty || trimmed == current.nickname) {
      return current;
    }
    final updated = current.copyWith(nickname: trimmed);
    _members = _members.map((m) => m.id == current.id ? updated : m).toList();
    onDataChanged();
    return updated;
  }

  @override
  Future<Family> createFamily({required String nickname}) async {
    final trimmed = nickname.trim().isEmpty ? '보호자' : nickname.trim();
    final code = _generate6CharCode();
    _family = Family(
      id: nextId('fam'),
      inviteCode: code,
      createdAt: DateTime.now(),
    );
    final creator = FamilyMember(
      id: nextId('mem'),
      familyId: _family.id,
      userId: nextId('user'),
      nickname: trimmed,
    );
    _members = [creator];
    _currentMemberId = creator.id;
    onDataChanged();
    return _family;
  }

  @override
  Future<Family?> joinFamilyByCode({
    required String inviteCode,
    required String nickname,
  }) async {
    final normalized = inviteCode.trim().toUpperCase();
    if (normalized.length != 6) return null;

    final trimmedNick = nickname.trim().isEmpty ? '가족' : nickname.trim();
    // 데모 모드에서는 6자리 코드 입력 시 해당 코드 가족으로 합류 시뮬레이션
    _family = Family(
      id: _family.id,
      inviteCode: normalized,
      createdAt: _family.createdAt,
    );

    final existingIdx = _members.indexWhere((m) => m.nickname == trimmedNick);
    if (existingIdx != -1) {
      _currentMemberId = _members[existingIdx].id;
    } else {
      final joined = FamilyMember(
        id: nextId('mem'),
        familyId: _family.id,
        userId: nextId('user'),
        nickname: trimmedNick,
      );
      _members = [..._members, joined];
      _currentMemberId = joined.id;
    }
    onDataChanged();
    return _family;
  }

  String _generate6CharCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final seed = DateTime.now().microsecondsSinceEpoch + _idCounter++;
    final buffer = StringBuffer();
    var value = seed;
    for (int i = 0; i < 6; i++) {
      buffer.write(chars[value % chars.length]);
      value = (value ~/ chars.length) + 17 * (i + 1);
    }
    return buffer.toString();
  }

  @override
  List<Pet> getPets() => List.unmodifiable(_pets);

  @override
  Pet? getPetById(String petId) {
    for (final pet in _pets) {
      if (pet.id == petId) return pet;
    }
    return null;
  }

  @override
  Pet addPet(Pet pet) {
    final created = pet.copyWith(
      id: pet.id.isEmpty ? nextId('pet') : pet.id,
      familyId: pet.familyId.isEmpty ? _family.id : pet.familyId,
    );
    _pets = [..._pets, created];
    onDataChanged();
    return created;
  }

  @override
  Pet updatePet(Pet pet) {
    _pets = _pets.map((p) => p.id == pet.id ? pet : p).toList();
    onDataChanged();
    return pet;
  }

  @override
  Pet? deletePet(String petId) {
    if (_pets.length <= 1) return null; // 최소 1마리는 유지
    final idx = _pets.indexWhere((p) => p.id == petId);
    if (idx == -1) return null;
    final removed = _pets[idx];
    final removedMedIds = _medications
        .where((m) => m.petId == petId)
        .map((m) => m.id)
        .toSet();
    _pets = List.of(_pets)..removeAt(idx);
    _medications = _medications.where((m) => m.petId != petId).toList();
    _doseLogs =
        _doseLogs.where((l) => !removedMedIds.contains(l.medicationId)).toList();
    _observationNotes =
        _observationNotes.where((n) => n.petId != petId).toList();
    _vitalRecords = _vitalRecords.where((v) => v.petId != petId).toList();
    onDataChanged();
    return removed;
  }

  @override
  List<Medication> getMedicationsForPet(String petId) {
    return List.unmodifiable(
      _medications.where((m) => m.petId == petId).toList(),
    );
  }

  @override
  Medication? getMedicationById(String medicationId) {
    for (final med in _medications) {
      if (med.id == medicationId) return med;
    }
    return null;
  }

  @override
  Medication addMedication(Medication medication) {
    final created = medication.id.isEmpty
        ? medication.copyWith(id: nextId('med'))
        : medication;
    _medications = [..._medications, created];
    onDataChanged();
    return created;
  }

  @override
  Medication updateMedication(Medication medication) {
    _medications = _medications
        .map((m) => m.id == medication.id ? medication : m)
        .toList();
    onDataChanged();
    return medication;
  }

  @override
  Medication? deleteMedication(String medicationId) {
    final idx = _medications.indexWhere((m) => m.id == medicationId);
    if (idx == -1) return null;
    final removed = _medications[idx];
    _medications = List.of(_medications)..removeAt(idx);
    _doseLogs = _doseLogs.where((l) => l.medicationId != medicationId).toList();
    onDataChanged();
    return removed;
  }

  @override
  List<DoseLog> getDoseLogsForPet(String petId) {
    final medIds = _medications
        .where((m) => m.petId == petId)
        .map((m) => m.id)
        .toSet();
    final logs =
        _doseLogs.where((log) => medIds.contains(log.medicationId)).toList()
          ..sort((a, b) => b.administeredAt.compareTo(a.administeredAt));
    return List.unmodifiable(logs);
  }

  @override
  List<DoseLog> getDoseLogsForMedication(String medicationId) {
    final logs = _doseLogs
        .where((log) => log.medicationId == medicationId)
        .toList()
      ..sort((a, b) => b.administeredAt.compareTo(a.administeredAt));
    return List.unmodifiable(logs);
  }

  @override
  DoseLog addDoseLog(DoseLog log) {
    final created = log.id.isEmpty ? log.copyWith(id: nextId('log')) : log;
    _doseLogs = [..._doseLogs, created];
    onDataChanged();
    return created;
  }

  @override
  DoseLog? removeDoseLog(String logId) {
    final idx = _doseLogs.indexWhere((l) => l.id == logId);
    if (idx == -1) return null;
    final removed = _doseLogs[idx];
    _doseLogs = List.of(_doseLogs)..removeAt(idx);
    onDataChanged();
    return removed;
  }

  @override
  List<ObservationNote> getObservationNotesForPet(String petId) {
    final notes = _observationNotes.where((n) => n.petId == petId).toList()
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return List.unmodifiable(notes);
  }

  @override
  ObservationNote addObservationNote(ObservationNote note) {
    final created = note.id.isEmpty
        ? ObservationNote(
            id: nextId('obs'),
            petId: note.petId,
            tag: note.tag,
            loggedByNickname: note.loggedByNickname,
            recordedAt: note.recordedAt,
            memo: note.memo,
          )
        : note;
    _observationNotes = [..._observationNotes, created];
    onDataChanged();
    return created;
  }

  @override
  ObservationNote? removeObservationNote(String noteId) {
    final idx = _observationNotes.indexWhere((n) => n.id == noteId);
    if (idx == -1) return null;
    final removed = _observationNotes[idx];
    _observationNotes = List.of(_observationNotes)..removeAt(idx);
    onDataChanged();
    return removed;
  }

  @override
  List<VitalRecord> getVitalRecordsForPet(String petId) {
    final records = _vitalRecords.where((v) => v.petId == petId).toList()
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return List.unmodifiable(records);
  }

  @override
  VitalRecord addVitalRecord(VitalRecord record) {
    final created =
        record.id.isEmpty ? record.copyWith(id: nextId('vit')) : record;
    _vitalRecords = [created, ..._vitalRecords];
    if (created.type == VitalType.weight) {
      final pet = getPetById(created.petId);
      if (pet != null) {
        updatePet(pet.copyWith(weightKg: created.value));
      }
    }
    onDataChanged();
    return created;
  }

  @override
  VitalRecord? removeVitalRecord(String recordId) {
    final idx = _vitalRecords.indexWhere((v) => v.id == recordId);
    if (idx == -1) return null;
    final removed = _vitalRecords[idx];
    _vitalRecords = List.of(_vitalRecords)..removeAt(idx);
    onDataChanged();
    return removed;
  }

  /// 하위 클래스(로컬 영속 저장소)에서 변경 시 디스크/스토리지에 저장하기 위한 훅
  void onDataChanged() {}

  /// 현재 전체 상태를 JSON 문자열로 직렬화
  String exportSnapshotJson() {
    return jsonEncode({
      'id_counter': _idCounter,
      'family': _family.toJson(),
      'members': _members.map((e) => e.toJson()).toList(),
      'current_member_id': _currentMemberId,
      'pets': _pets.map((e) => e.toJson()).toList(),
      'medications': _medications.map((e) => e.toJson()).toList(),
      'dose_logs': _doseLogs.map((e) => e.toJson()).toList(),
      'observation_notes': _observationNotes.map((e) => e.toJson()).toList(),
      'vital_records': _vitalRecords.map((e) => e.toJson()).toList(),
    });
  }

  /// JSON 스냅샷으로부터 전체 상태 복원 (손상 시 false 반환하고 시드 유지)
  bool restoreSnapshotJson(String rawJson) {
    try {
      final map = jsonDecode(rawJson) as Map<String, dynamic>;
      final restoredPets = (map['pets'] as List<dynamic>)
          .map((e) => Pet.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final restoredMembers = (map['members'] as List<dynamic>)
          .map(
            (e) => FamilyMember.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      if (restoredPets.isEmpty || restoredMembers.isEmpty) {
        return false;
      }

      _idCounter = (map['id_counter'] as num?)?.toInt() ?? 1000;
      _family = Family.fromJson(
        Map<String, dynamic>.from(map['family'] as Map),
      );
      _members = restoredMembers;
      _currentMemberId = (map['current_member_id'] as String?) ??
          restoredMembers.first.id;
      _pets = restoredPets;
      _medications = (map['medications'] as List<dynamic>)
          .map((e) => Medication.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      _doseLogs = (map['dose_logs'] as List<dynamic>)
          .map((e) => DoseLog.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      _observationNotes = (map['observation_notes'] as List<dynamic>)
          .map(
            (e) => ObservationNote.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
      final rawVitals = map['vital_records'] as List<dynamic>? ?? const [];
      _vitalRecords = rawVitals
          .map((e) => VitalRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {}
}
