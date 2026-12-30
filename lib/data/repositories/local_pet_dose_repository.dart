import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'mock_pet_dose_repository.dart';

/// [Data Layer] 오프라인/로컬/Web PWA 실행 시 모든 기록(반려동물·약품·투약·증상·가족)을
/// SharedPreferences(JSON)에 영속 저장하는 로컬 저장소.
class LocalPetDoseRepository extends MockPetDoseRepository {
  LocalPetDoseRepository({
    required this._prefs,
    super.referenceNow,
  }) {
    final saved = _prefs.getString(_storageKey);
    if (saved != null && saved.isNotEmpty) {
      restoreSnapshotJson(saved);
    }
  }

  static const String _storageKey = 'petdose_local_state_v1';

  final SharedPreferences _prefs;

  @override
  void onDataChanged() {
    unawaited(_prefs.setString(_storageKey, exportSnapshotJson()));
  }
}
