import 'medication.dart';

/// 주사 / 피하수액 부위 (4분할: 왼쪽 어깨, 오른쪽 어깨, 왼쪽 등, 오른쪽 등)
enum InjectionSite {
  leftShoulder('left_shoulder', '왼쪽 어깨', '좌측 견갑'),
  rightShoulder('right_shoulder', '오른쪽 어깨', '우측 견갑'),
  leftBack('left_back', '왼쪽 등', '좌측 요배'),
  rightBack('right_back', '오른쪽 등', '우측 요배');

  const InjectionSite(this.value, this.labelKo, this.shortMedicalKo);

  final String value;
  final String labelKo;
  final String shortMedicalKo;

  static InjectionSite? fromValue(String? value) {
    if (value == null) return null;
    for (final site in InjectionSite.values) {
      if (site.value == value) return site;
    }
    return null;
  }
}

/// 수의사 리포트용 원탭 특이사항 태그
enum SymptomTag {
  vomiting('vomiting', '구토'),
  poorAppetite('poor_appetite', '식욕부진'),
  lethargy('lethargy', '기력저하'),
  polydipsia('polydipsia', '음수량 증가'),
  coughing('coughing', '기침/호흡곤란'),
  diarrhea('diarrhea', '설사/무른변'),
  swelling('swelling', '주사부위 부음');

  const SymptomTag(this.value, this.labelKo);

  final String value;
  final String labelKo;

  static SymptomTag? fromValue(String value) {
    for (final tag in SymptomTag.values) {
      if (tag.value == value) return tag;
    }
    return null;
  }
}

/// 투약 기록 모델 (`dose_logs` 테이블)
class DoseLog {
  const DoseLog({
    required this.id,
    required this.medicationId,
    required this.loggedByNickname,
    required this.administeredAt,
    this.scheduleSlot,
    this.injectionSite,
    this.symptomTags = const [],
  });

  final String id;
  final String medicationId;
  final String loggedByNickname;
  final DateTime administeredAt;
  final ScheduleSlot? scheduleSlot;
  final InjectionSite? injectionSite;
  final List<SymptomTag> symptomTags;

  DoseLog copyWith({
    String? id,
    String? medicationId,
    String? loggedByNickname,
    DateTime? administeredAt,
    ScheduleSlot? scheduleSlot,
    InjectionSite? injectionSite,
    List<SymptomTag>? symptomTags,
  }) {
    return DoseLog(
      id: id ?? this.id,
      medicationId: medicationId ?? this.medicationId,
      loggedByNickname: loggedByNickname ?? this.loggedByNickname,
      administeredAt: administeredAt ?? this.administeredAt,
      scheduleSlot: scheduleSlot ?? this.scheduleSlot,
      injectionSite: injectionSite ?? this.injectionSite,
      symptomTags: symptomTags ?? this.symptomTags,
    );
  }

  factory DoseLog.fromJson(Map<String, dynamic> json) {
    final rawTags = (json['symptom_tags'] as List<dynamic>? ?? []);
    return DoseLog(
      id: json['id'] as String,
      medicationId: json['medication_id'] as String,
      loggedByNickname: json['logged_by_nickname'] as String,
      administeredAt: DateTime.parse(json['administered_at'] as String),
      scheduleSlot: json['schedule_slot'] != null
          ? ScheduleSlot.fromValue(json['schedule_slot'] as String)
          : null,
      injectionSite:
          InjectionSite.fromValue(json['injection_site'] as String?),
      symptomTags: rawTags
          .map((e) => SymptomTag.fromValue(e as String))
          .whereType<SymptomTag>()
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'medication_id': medicationId,
      'logged_by_nickname': loggedByNickname,
      'administered_at': administeredAt.toIso8601String(),
      if (scheduleSlot != null) 'schedule_slot': scheduleSlot!.value,
      'injection_site': injectionSite?.value,
      'symptom_tags': symptomTags.map((e) => e.value).toList(),
    };
  }
}

/// 독립적인 특이사항 메모 기록 (리포트 화면에서 원탭으로 추가하는 일일 관찰 태그)
class ObservationNote {
  const ObservationNote({
    required this.id,
    required this.petId,
    required this.tag,
    required this.loggedByNickname,
    required this.recordedAt,
  });

  final String id;
  final String petId;
  final SymptomTag tag;
  final String loggedByNickname;
  final DateTime recordedAt;
}
