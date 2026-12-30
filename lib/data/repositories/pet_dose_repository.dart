import '../models/models.dart';

/// Data Layer 저장소 인터페이스.
/// - [MockPetDoseRepository]: 로컬/데모 실행 및 유닛 테스트용
/// - [SupabasePetDoseRepository]: Supabase Auth + PostgreSQL + Realtime 실시간 가족 동기화용
abstract class PetDoseRepository {
  /// 실제 Supabase Realtime 연결 여부
  bool get isRealtimeConnected;

  /// 다른 가족 기기에서 Realtime 변경이 도착했을 때 알림 스트림
  Stream<void> get onRemoteChange;

  /// 가장 최근 원격 가족 동기화 요약 메시지 (인앱 토스트 안내용)
  String? get lastRemoteSyncSummary;

  Family getFamily();
  List<FamilyMember> getFamilyMembers();
  FamilyMember getCurrentMember();
  void setCurrentMember(String memberId);
  FamilyMember updateMemberNickname(String nickname);

  /// 온보딩 완료 시 내 호칭·첫 반려동물·선택적 첫 약품으로 새 작업공간 초기화
  Future<void> initializeFreshWorkspace({
    required String nickname,
    required Pet firstPet,
    Medication? firstMedication,
  });

  /// 샘플 데모 데이터(초코·나비 30일 기록)로 전환
  void loadDemoWorkspace();

  /// 소셜 로그인 계정 연동 (Supabase OAuth / 로컬 데모)
  Future<bool> linkSocialProvider(SocialAuthProvider provider);

  /// 새 가족 그룹 생성 (6자리 초대 코드 발급)
  Future<Family> createFamily({required String nickname});

  /// 6자리 초대 코드로 가족 그룹 합류 (유효하지 않으면 null 반환)
  Future<Family?> joinFamilyByCode({
    required String inviteCode,
    required String nickname,
  });

  List<Pet> getPets();
  Pet? getPetById(String petId);
  Pet addPet(Pet pet);
  Pet updatePet(Pet pet);
  Pet? deletePet(String petId);

  List<Medication> getMedicationsForPet(String petId);
  Medication? getMedicationById(String medicationId);
  Medication addMedication(Medication medication);
  Medication updateMedication(Medication medication);
  Medication? deleteMedication(String medicationId);

  List<DoseLog> getDoseLogsForPet(String petId);
  List<DoseLog> getDoseLogsForMedication(String medicationId);
  DoseLog addDoseLog(DoseLog log);
  DoseLog? removeDoseLog(String logId);

  List<ObservationNote> getObservationNotesForPet(String petId);
  ObservationNote addObservationNote(ObservationNote note);
  ObservationNote? removeObservationNote(String noteId);

  List<VitalRecord> getVitalRecordsForPet(String petId);
  VitalRecord addVitalRecord(VitalRecord record);
  VitalRecord? removeVitalRecord(String recordId);

  void dispose();
}
