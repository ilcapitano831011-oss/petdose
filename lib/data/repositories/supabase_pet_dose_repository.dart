import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../utils/uuid_v4.dart';
import 'pet_dose_repository.dart';

/// [Data Layer] Supabase Auth(익명 로그인) + PostgreSQL CRUD + Realtime 가족 동기화 저장소.
/// 로컬 캐시를 동기적으로 제공해 UI 즉시 반응성을 유지하고,
/// 모든 쓰기 및 원격 Realtime 이벤트를 Supabase와 양방향 동기화한다.
class SupabasePetDoseRepository implements PetDoseRepository {
  SupabasePetDoseRepository(this._client);

  final SupabaseClient _client;
  final StreamController<void> _remoteChangeController =
      StreamController<void>.broadcast();

  RealtimeChannel? _channel;
  bool _realtimeConnected = false;
  String? _lastRemoteSyncSummary;

  late Family _family;
  List<FamilyMember> _members = [];
  late FamilyMember _currentMember;
  List<Pet> _pets = [];
  List<Medication> _medications = [];
  List<DoseLog> _doseLogs = [];
  List<ObservationNote> _observationNotes = [];
  List<VitalRecord> _vitalRecords = [];

  @override
  bool get isRealtimeConnected => _realtimeConnected;

  @override
  Stream<void> get onRemoteChange => _remoteChangeController.stream;

  @override
  String? get lastRemoteSyncSummary => _lastRemoteSyncSummary;

  /// 익명 로그인 → 기존 가족 복원(없으면 새 가족 + 기본 반려동물 생성) → Realtime 구독 시작
  Future<void> initialize({String defaultNickname = '보호자'}) async {
    if (_client.auth.currentUser == null) {
      await _client.auth.signInAnonymously();
    }
    final userId = _client.auth.currentUser!.id;

    // 1. 기존 소속 가족 조회
    final existingMemberships = await _client
        .from('family_members')
        .select('id, family_id, user_id, nickname')
        .eq('user_id', userId)
        .limit(1);

    if (existingMemberships.isEmpty) {
      await createFamily(nickname: defaultNickname);
    } else {
      final first = existingMemberships.first;
      final familyRow = await _client
          .from('families')
          .select()
          .eq('id', first['family_id'] as String)
          .single();
      _family = Family.fromJson(familyRow);
      _currentMember = FamilyMember.fromJson(first);
      await _loadFamilyData();
      _subscribeRealtime();
    }
  }

  Future<void> _loadFamilyData() async {
    final memberRows = await _client
        .from('family_members')
        .select()
        .eq('family_id', _family.id);
    _members = memberRows.map(FamilyMember.fromJson).toList();

    final uid = _client.auth.currentUser?.id;
    if (uid != null && _members.isNotEmpty) {
      _currentMember = _members.firstWhere(
        (m) => m.userId == uid,
        orElse: () => _members.first,
      );
    }

    final petRows =
        await _client.from('pets').select().eq('family_id', _family.id);
    _pets = petRows.map(Pet.fromJson).toList();

    // 새로 만든 가족에 반려동물이 없으면 첫 기본 프로필 생성
    if (_pets.isEmpty) {
      final insertedPet = await _client
          .from('pets')
          .insert({
            'family_id': _family.id,
            'name': '초코',
            'species': 'dog',
            'weight_kg': 5.0,
            'avoided_sites': <String>[],
          })
          .select()
          .single();
      _pets = [Pet.fromJson(insertedPet)];
    }

    final petIds = _pets.map((p) => p.id).toList();
    final medRows = await _client
        .from('medications')
        .select()
        .inFilter('pet_id', petIds);
    _medications = medRows.map(Medication.fromJson).toList();

    final medIds = _medications.map((m) => m.id).toList();
    if (medIds.isNotEmpty) {
      final logRows = await _client
          .from('dose_logs')
          .select()
          .inFilter('medication_id', medIds)
          .order('administered_at', ascending: false);
      _doseLogs = logRows.map(DoseLog.fromJson).toList();
    } else {
      _doseLogs = [];
    }

    final noteRows = await _client
        .from('observation_notes')
        .select()
        .inFilter('pet_id', petIds)
        .order('recorded_at', ascending: false);
    _observationNotes = noteRows.map(ObservationNote.fromJson).toList();

    try {
      final vitalRows = await _client
          .from('vital_records')
          .select()
          .inFilter('pet_id', petIds)
          .order('recorded_at', ascending: false);
      _vitalRecords = vitalRows.map(VitalRecord.fromJson).toList();
    } catch (_) {
      _vitalRecords = [];
    }
  }

  void _subscribeRealtime() {
    _channel?.unsubscribe();
    final channel = _client.channel('petdose_family_${_family.id}');

    void onChange(PostgresChangePayload payload) async {
      final previousLogIds = _doseLogs.map((l) => l.id).toSet();
      await _loadFamilyData();
      _lastRemoteSyncSummary = _buildRemoteSyncSummary(
        payload: payload,
        previousLogIds: previousLogIds,
      );
      if (!_remoteChangeController.isClosed) {
        _remoteChangeController.add(null);
      }
    }

    channel
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'dose_logs',
        callback: onChange,
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'medications',
        callback: onChange,
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'pets',
        callback: onChange,
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'family_members',
        callback: onChange,
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'observation_notes',
        callback: onChange,
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'vital_records',
        callback: onChange,
      )
      ..subscribe((status, _) {
        _realtimeConnected = status == RealtimeSubscribeStatus.subscribed;
        if (!_remoteChangeController.isClosed) {
          _remoteChangeController.add(null);
        }
      });

    _channel = channel;
  }

  String? _buildRemoteSyncSummary({
    required PostgresChangePayload payload,
    required Set<String> previousLogIds,
  }) {
    if (payload.table == 'dose_logs' &&
        payload.eventType == PostgresChangeEvent.insert) {
      final newLogs = _doseLogs.where((l) => !previousLogIds.contains(l.id));
      if (newLogs.isNotEmpty) {
        final log = newLogs.first;
        if (log.loggedByNickname != _currentMember.nickname) {
          final med = getMedicationById(log.medicationId);
          final medName = med?.name ?? '투약';
          return '방금 ${log.loggedByNickname}님이 $medName을(를) 완료했어요.';
        }
      }
    }
    return null;
  }

  @override
  Family getFamily() => _family;

  @override
  List<FamilyMember> getFamilyMembers() => List.unmodifiable(_members);

  @override
  FamilyMember getCurrentMember() => _currentMember;

  @override
  void setCurrentMember(String memberId) {
    final found = _members.where((m) => m.id == memberId);
    if (found.isNotEmpty) {
      _currentMember = found.first;
    }
  }

  @override
  FamilyMember updateMemberNickname(String nickname) {
    final trimmed = nickname.trim();
    if (trimmed.isEmpty || trimmed == _currentMember.nickname) {
      return _currentMember;
    }
    final updated = _currentMember.copyWith(nickname: trimmed);
    _currentMember = updated;
    _members = _members.map((m) => m.id == updated.id ? updated : m).toList();
    unawaited(
      _client
          .from('family_members')
          .update({'nickname': trimmed})
          .eq('id', updated.id),
    );
    return updated;
  }

  @override
  Future<void> initializeFreshWorkspace({
    required String nickname,
    required Pet firstPet,
    Medication? firstMedication,
  }) async {
    updateMemberNickname(nickname);
    if (_pets.isNotEmpty) {
      final updatedPet = updatePet(
        _pets.first.copyWith(
          name: firstPet.name,
          species: firstPet.species,
          weightKg: firstPet.weightKg,
        ),
      );
      if (firstMedication != null) {
        addMedication(firstMedication.copyWith(petId: updatedPet.id));
      }
    } else {
      final createdPet = addPet(firstPet);
      if (firstMedication != null) {
        addMedication(firstMedication.copyWith(petId: createdPet.id));
      }
    }
  }

  @override
  void loadDemoWorkspace() {
    // Supabase 실시간 모드에서는 원격 DB 데이터를 유지한다.
  }

  @override
  Future<bool> linkSocialProvider(SocialAuthProvider provider) async {
    try {
      final oauthProvider = switch (provider) {
        SocialAuthProvider.apple => OAuthProvider.apple,
        SocialAuthProvider.google => OAuthProvider.google,
        SocialAuthProvider.kakao => OAuthProvider.kakao,
      };
      await _client.auth.linkIdentity(oauthProvider);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<Family> createFamily({required String nickname}) async {
    final response = await _client.rpc(
      'create_family_with_member',
      params: {'p_nickname': nickname},
    );
    _family = Family.fromJson(Map<String, dynamic>.from(response as Map));
    await _loadFamilyData();
    _subscribeRealtime();
    return _family;
  }

  @override
  Future<Family?> joinFamilyByCode({
    required String inviteCode,
    required String nickname,
  }) async {
    final response = await _client.rpc(
      'join_family_by_code',
      params: {
        'p_invite_code': inviteCode.trim().toUpperCase(),
        'p_nickname': nickname.trim(),
      },
    );
    if (response == null) return null;
    _family = Family.fromJson(Map<String, dynamic>.from(response as Map));
    await _loadFamilyData();
    _subscribeRealtime();
    return _family;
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
    final id = pet.id.isEmpty ? UuidV4.generate() : pet.id;
    final created = pet.copyWith(
      id: id,
      familyId: pet.familyId.isEmpty ? _family.id : pet.familyId,
    );
    _pets = [..._pets, created];
    unawaited(
      _client.from('pets').insert({
        'id': created.id,
        'family_id': created.familyId,
        'name': created.name,
        'species': created.species.value,
        'weight_kg': created.weightKg,
        'avoided_sites': created.avoidedSites.map((e) => e.value).toList(),
      }),
    );
    return created;
  }

  @override
  Pet updatePet(Pet pet) {
    _pets = _pets.map((p) => p.id == pet.id ? pet : p).toList();
    unawaited(
      _client
          .from('pets')
          .update({
            'name': pet.name,
            'species': pet.species.value,
            'weight_kg': pet.weightKg,
            'avoided_sites': pet.avoidedSites.map((e) => e.value).toList(),
          })
          .eq('id', pet.id),
    );
    return pet;
  }

  @override
  Pet? deletePet(String petId) {
    if (_pets.length <= 1) return null;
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
    unawaited(_client.from('pets').delete().eq('id', petId));
    return removed;
  }

  @override
  List<Medication> getMedicationsForPet(String petId) => List.unmodifiable(
        _medications.where((m) => m.petId == petId).toList(),
      );

  @override
  Medication? getMedicationById(String medicationId) {
    for (final med in _medications) {
      if (med.id == medicationId) return med;
    }
    return null;
  }

  @override
  Medication addMedication(Medication medication) {
    final id = medication.id.isEmpty ? UuidV4.generate() : medication.id;
    final created = medication.copyWith(id: id);
    _medications = [..._medications, created];

    unawaited(
      _client.from('medications').insert({
        'id': created.id,
        'pet_id': created.petId,
        'name': created.name,
        'type': created.type.value,
        'dosage_amount': created.dosageAmount,
        'dosage_unit': created.dosageUnit,
        'stock_remaining': created.stockRemaining,
        'schedule_times':
            created.scheduleTimes.map((e) => e.toJson()).toList(),
        'recurrence_type': created.recurrenceType.value,
        'interval_days': created.intervalDays,
        'weekdays': created.weekdays,
        if (created.startDate != null)
          'start_date': created.startDate!.toIso8601String(),
      }),
    );

    return created;
  }

  @override
  Medication updateMedication(Medication medication) {
    _medications = _medications
        .map((m) => m.id == medication.id ? medication : m)
        .toList();
    unawaited(
      _client
          .from('medications')
          .update({
            'name': medication.name,
            'type': medication.type.value,
            'dosage_amount': medication.dosageAmount,
            'dosage_unit': medication.dosageUnit,
            'stock_remaining': medication.stockRemaining,
            'schedule_times':
                medication.scheduleTimes.map((e) => e.toJson()).toList(),
            'recurrence_type': medication.recurrenceType.value,
            'interval_days': medication.intervalDays,
            'weekdays': medication.weekdays,
            'start_date': medication.startDate?.toIso8601String(),
          })
          .eq('id', medication.id),
    );
    return medication;
  }

  @override
  Medication? deleteMedication(String medicationId) {
    final idx = _medications.indexWhere((m) => m.id == medicationId);
    if (idx == -1) return null;
    final removed = _medications[idx];
    _medications = List.of(_medications)..removeAt(idx);
    _doseLogs = _doseLogs.where((l) => l.medicationId != medicationId).toList();
    unawaited(_client.from('medications').delete().eq('id', medicationId));
    return removed;
  }

  @override
  List<DoseLog> getDoseLogsForPet(String petId) {
    final medIds = _medications
        .where((m) => m.petId == petId)
        .map((m) => m.id)
        .toSet();
    final logs = _doseLogs
        .where((l) => medIds.contains(l.medicationId))
        .toList()
      ..sort((a, b) => b.administeredAt.compareTo(a.administeredAt));
    return List.unmodifiable(logs);
  }

  @override
  List<DoseLog> getDoseLogsForMedication(String medicationId) {
    final logs = _doseLogs
        .where((l) => l.medicationId == medicationId)
        .toList()
      ..sort((a, b) => b.administeredAt.compareTo(a.administeredAt));
    return List.unmodifiable(logs);
  }

  @override
  DoseLog addDoseLog(DoseLog log) {
    final id = log.id.isEmpty ? UuidV4.generate() : log.id;
    final created = log.copyWith(id: id);
    _doseLogs = [created, ..._doseLogs];

    unawaited(
      _client.from('dose_logs').insert({
        'id': created.id,
        'medication_id': created.medicationId,
        'logged_by_nickname': created.loggedByNickname,
        'administered_at': created.administeredAt.toIso8601String(),
        'schedule_slot': created.scheduleSlot?.value,
        'injection_site': created.injectionSite?.value,
        'symptom_tags': created.symptomTags.map((e) => e.value).toList(),
        if (created.actualDosage != null) 'actual_dosage': created.actualDosage,
        if (created.memo != null) 'memo': created.memo,
      }),
    );

    // Phase 2+: 가족 원격 푸시 Edge Function 비동기 호출 (미배포 시 안전 무시)
    unawaited(
      _client.functions
          .invoke(
            'notify-family-dose',
            body: {
              'family_id': _family.id,
              'dose_log_id': created.id,
              'medication_id': created.medicationId,
              'logged_by_nickname': created.loggedByNickname,
              'injection_site': created.injectionSite?.labelKo,
            },
          )
          .catchError((_) => FunctionResponse(status: 200)),
    );

    return created;
  }

  @override
  DoseLog? removeDoseLog(String logId) {
    final idx = _doseLogs.indexWhere((l) => l.id == logId);
    if (idx == -1) return null;
    final removed = _doseLogs[idx];
    _doseLogs = List.of(_doseLogs)..removeAt(idx);
    unawaited(_client.from('dose_logs').delete().eq('id', logId));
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
    final id = note.id.isEmpty ? UuidV4.generate() : note.id;
    final created = ObservationNote(
      id: id,
      petId: note.petId,
      tag: note.tag,
      loggedByNickname: note.loggedByNickname,
      recordedAt: note.recordedAt,
      memo: note.memo,
    );
    _observationNotes = [created, ..._observationNotes];

    unawaited(
      _client.from('observation_notes').insert({
        'id': created.id,
        'pet_id': created.petId,
        'tag': created.tag.value,
        'logged_by_nickname': created.loggedByNickname,
        'recorded_at': created.recordedAt.toIso8601String(),
        if (created.memo != null) 'memo': created.memo,
      }),
    );

    return created;
  }

  @override
  ObservationNote? removeObservationNote(String noteId) {
    final idx = _observationNotes.indexWhere((n) => n.id == noteId);
    if (idx == -1) return null;
    final removed = _observationNotes[idx];
    _observationNotes = List.of(_observationNotes)..removeAt(idx);
    unawaited(_client.from('observation_notes').delete().eq('id', noteId));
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
    final id = record.id.isEmpty ? UuidV4.generate() : record.id;
    final created = record.copyWith(id: id);
    _vitalRecords = [created, ..._vitalRecords];
    if (created.type == VitalType.weight) {
      final pet = getPetById(created.petId);
      if (pet != null) {
        updatePet(pet.copyWith(weightKg: created.value));
      }
    }
    unawaited(
      _client.from('vital_records').insert({
        'id': created.id,
        'pet_id': created.petId,
        'type': created.type.value,
        'value': created.value,
        'logged_by_nickname': created.loggedByNickname,
        'recorded_at': created.recordedAt.toIso8601String(),
        if (created.contextTag != null) 'context_tag': created.contextTag,
        if (created.memo != null) 'memo': created.memo,
      }),
    );
    return created;
  }

  @override
  VitalRecord? removeVitalRecord(String recordId) {
    final idx = _vitalRecords.indexWhere((v) => v.id == recordId);
    if (idx == -1) return null;
    final removed = _vitalRecords[idx];
    _vitalRecords = List.of(_vitalRecords)..removeAt(idx);
    unawaited(_client.from('vital_records').delete().eq('id', recordId));
    return removed;
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _remoteChangeController.close();
  }
}
