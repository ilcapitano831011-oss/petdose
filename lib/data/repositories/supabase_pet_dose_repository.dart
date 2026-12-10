import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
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

  late Family _family;
  List<FamilyMember> _members = [];
  late FamilyMember _currentMember;
  List<Pet> _pets = [];
  List<Medication> _medications = [];
  List<DoseLog> _doseLogs = [];
  List<ObservationNote> _observationNotes = [];

  @override
  bool get isRealtimeConnected => _realtimeConnected;

  @override
  Stream<void> get onRemoteChange => _remoteChangeController.stream;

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
    _observationNotes = noteRows.map(_observationNoteFromJson).toList();
  }

  void _subscribeRealtime() {
    _channel?.unsubscribe();
    final channel = _client.channel('petdose_family_${_family.id}');

    void onChange(PostgresChangePayload _) async {
      await _loadFamilyData();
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
      ..subscribe((status, _) {
        _realtimeConnected = status == RealtimeSubscribeStatus.subscribed;
        if (!_remoteChangeController.isClosed) {
          _remoteChangeController.add(null);
        }
      });

    _channel = channel;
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
    final tempId = medication.id.isEmpty
        ? 'tmp_med_${DateTime.now().microsecondsSinceEpoch}'
        : medication.id;
    final optimistic = medication.copyWith(id: tempId);
    _medications = [..._medications, optimistic];

    unawaited(
      _client
          .from('medications')
          .insert({
            'pet_id': medication.petId,
            'name': medication.name,
            'type': medication.type.value,
            'dosage_amount': medication.dosageAmount,
            'dosage_unit': medication.dosageUnit,
            'stock_remaining': medication.stockRemaining,
            'schedule_times':
                medication.scheduleTimes.map((e) => e.toJson()).toList(),
          })
          .select()
          .single()
          .then((row) {
            final saved = Medication.fromJson(row);
            _medications = _medications
                .map((m) => m.id == tempId ? saved : m)
                .toList();
            if (!_remoteChangeController.isClosed) {
              _remoteChangeController.add(null);
            }
          }),
    );

    return optimistic;
  }

  @override
  Medication updateMedication(Medication medication) {
    _medications = _medications
        .map((m) => m.id == medication.id ? medication : m)
        .toList();
    if (!medication.id.startsWith('tmp_')) {
      unawaited(
        _client
            .from('medications')
            .update({'stock_remaining': medication.stockRemaining})
            .eq('id', medication.id),
      );
    }
    return medication;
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
    final tempId = log.id.isEmpty
        ? 'tmp_log_${DateTime.now().microsecondsSinceEpoch}'
        : log.id;
    final optimistic = log.copyWith(id: tempId);
    _doseLogs = [optimistic, ..._doseLogs];

    if (!log.medicationId.startsWith('tmp_')) {
      unawaited(
        _client
            .from('dose_logs')
            .insert({
              'medication_id': log.medicationId,
              'logged_by_nickname': log.loggedByNickname,
              'administered_at': log.administeredAt.toIso8601String(),
              'schedule_slot': log.scheduleSlot?.value,
              'injection_site': log.injectionSite?.value,
              'symptom_tags': log.symptomTags.map((e) => e.value).toList(),
            })
            .select()
            .single()
            .then((row) {
              final saved = DoseLog.fromJson(row);
              _doseLogs =
                  _doseLogs.map((l) => l.id == tempId ? saved : l).toList();
            }),
      );
    }

    return optimistic;
  }

  @override
  DoseLog? removeDoseLog(String logId) {
    final idx = _doseLogs.indexWhere((l) => l.id == logId);
    if (idx == -1) return null;
    final removed = _doseLogs[idx];
    _doseLogs = List.of(_doseLogs)..removeAt(idx);
    if (!logId.startsWith('tmp_')) {
      unawaited(_client.from('dose_logs').delete().eq('id', logId));
    }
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
    final tempId = note.id.isEmpty
        ? 'tmp_obs_${DateTime.now().microsecondsSinceEpoch}'
        : note.id;
    final optimistic = ObservationNote(
      id: tempId,
      petId: note.petId,
      tag: note.tag,
      loggedByNickname: note.loggedByNickname,
      recordedAt: note.recordedAt,
    );
    _observationNotes = [optimistic, ..._observationNotes];

    unawaited(
      _client
          .from('observation_notes')
          .insert({
            'pet_id': note.petId,
            'tag': note.tag.value,
            'logged_by_nickname': note.loggedByNickname,
            'recorded_at': note.recordedAt.toIso8601String(),
          })
          .select()
          .single()
          .then((row) {
            final saved = _observationNoteFromJson(row);
            _observationNotes = _observationNotes
                .map((n) => n.id == tempId ? saved : n)
                .toList();
          }),
    );

    return optimistic;
  }

  @override
  ObservationNote? removeObservationNote(String noteId) {
    final idx = _observationNotes.indexWhere((n) => n.id == noteId);
    if (idx == -1) return null;
    final removed = _observationNotes[idx];
    _observationNotes = List.of(_observationNotes)..removeAt(idx);
    if (!noteId.startsWith('tmp_')) {
      unawaited(_client.from('observation_notes').delete().eq('id', noteId));
    }
    return removed;
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    _remoteChangeController.close();
  }

  ObservationNote _observationNoteFromJson(Map<String, dynamic> json) {
    return ObservationNote(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      tag: SymptomTag.fromValue(json['tag'] as String) ?? SymptomTag.vomiting,
      loggedByNickname: json['logged_by_nickname'] as String,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
    );
  }
}
