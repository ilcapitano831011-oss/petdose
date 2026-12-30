/// 핵심 바이탈 3종 (당뇨 혈당 · 심장병 안정 시 호흡수 SRR · 체중)
enum VitalType {
  bloodGlucose('blood_glucose', '혈당', 'mg/dL'),
  respiratoryRate('respiratory_rate', '안정 시 호흡수', '회/분'),
  weight('weight', '체중', 'kg');

  const VitalType(this.value, this.labelKo, this.unit);

  final String value;
  final String labelKo;
  final String unit;

  static VitalType fromValue(String value) {
    return VitalType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => VitalType.weight,
    );
  }
}

/// 바이탈 관찰 기록 모델 (`vital_records` 테이블)
class VitalRecord {
  const VitalRecord({
    required this.id,
    required this.petId,
    required this.type,
    required this.value,
    required this.loggedByNickname,
    required this.recordedAt,
    this.contextTag,
    this.memo,
  });

  final String id;
  final String petId;
  final VitalType type;
  final double value;
  final String loggedByNickname;
  final DateTime recordedAt;

  /// 예: 혈당의 경우 '식전' / '식후 2시간' / '인슐린 전', 호흡수는 '수면 중' 등
  final String? contextTag;
  final String? memo;

  String get formattedValue {
    final numStr = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
    return '$numStr ${type.unit}';
  }

  /// 임상 주의 범위 참고 플래그 (수의사 상담 참고용)
  bool get isWarningRange {
    switch (type) {
      case VitalType.bloodGlucose:
        return value < 70 || value >= 300;
      case VitalType.respiratoryRate:
        return value >= 30; // 수면/안정 시 분당 30회 이상이면 심부전/폐수종 주의
      case VitalType.weight:
        return false;
    }
  }

  VitalRecord copyWith({
    String? id,
    String? petId,
    VitalType? type,
    double? value,
    String? loggedByNickname,
    DateTime? recordedAt,
    String? contextTag,
    String? memo,
  }) {
    return VitalRecord(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      type: type ?? this.type,
      value: value ?? this.value,
      loggedByNickname: loggedByNickname ?? this.loggedByNickname,
      recordedAt: recordedAt ?? this.recordedAt,
      contextTag: contextTag ?? this.contextTag,
      memo: memo ?? this.memo,
    );
  }

  factory VitalRecord.fromJson(Map<String, dynamic> json) {
    return VitalRecord(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      type: VitalType.fromValue(json['type'] as String),
      value: (json['value'] as num).toDouble(),
      loggedByNickname: json['logged_by_nickname'] as String,
      recordedAt: DateTime.parse(json['recorded_at'] as String),
      contextTag: json['context_tag'] as String?,
      memo: json['memo'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'pet_id': petId,
      'type': type.value,
      'value': value,
      'logged_by_nickname': loggedByNickname,
      'recorded_at': recordedAt.toIso8601String(),
      if (contextTag != null) 'context_tag': contextTag,
      if (memo != null) 'memo': memo,
    };
  }
}
