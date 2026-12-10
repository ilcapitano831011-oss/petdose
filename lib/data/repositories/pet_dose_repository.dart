import '../models/models.dart';

/// Data Layer 저장소 인터페이스.
/// Phase 1: [MockPetDoseRepository]로 동작.
/// Phase 2: Supabase 기반 구현체로 교체 (Core/EventBus/View 무변경).
abstract class PetDoseRepository {
  Family getFamily();
  List<FamilyMember> getFamilyMembers();
  FamilyMember getCurrentMember();
  void setCurrentMember(String memberId);

  List<Pet> getPets();
  Pet? getPetById(String petId);

  List<Medication> getMedicationsForPet(String petId);
  Medication? getMedicationById(String medicationId);
  Medication addMedication(Medication medication);
  Medication updateMedication(Medication medication);

  List<DoseLog> getDoseLogsForPet(String petId);
  List<DoseLog> getDoseLogsForMedication(String medicationId);
  DoseLog addDoseLog(DoseLog log);
  DoseLog? removeDoseLog(String logId);

  List<ObservationNote> getObservationNotesForPet(String petId);
  ObservationNote addObservationNote(ObservationNote note);
  ObservationNote? removeObservationNote(String noteId);
}
