/// 약품 유형 (`medications.type`: 'pill' | 'injection' | 'fluid')
enum MedicationType {
  pill('pill', '알약/경구', '정'),
  injection('injection', '주사 (인슐린 등)', 'IU'),
  fluid('fluid', '피하수액', 'ml');

  const MedicationType(this.value, this.labelKo, this.defaultUnit);

  final String value;
  final String labelKo;
  final String defaultUnit;

  bool get requiresInjectionSite =>
      this == MedicationType.injection || this == MedicationType.fluid;

  static MedicationType fromValue(String value) {
    return MedicationType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => MedicationType.pill,
    );
  }
}

/// 투약 시간대 슬롯 (아침/점심/저녁/수시)
enum ScheduleSlot {
  morning('morning', '아침', '08:00'),
  noon('noon', '점심', '13:00'),
  evening('evening', '저녁', '20:00'),
  prn('prn', '수시', '필요 시');

  const ScheduleSlot(this.value, this.labelKo, this.defaultTimeLabel);

  final String value;
  final String labelKo;
  final String defaultTimeLabel;

  bool get isScheduled => this != ScheduleSlot.prn;

  static ScheduleSlot fromValue(String value) {
    return ScheduleSlot.values.firstWhere(
      (e) => e.value == value,
      orElse: () => ScheduleSlot.morning,
    );
  }
}

/// 투약 스케줄 항목 (`schedule_times` jsonb 배열 원소)
class ScheduleEntry {
  const ScheduleEntry({
    required this.slot,
    required this.timeLabel,
  });

  final ScheduleSlot slot;
  final String timeLabel; // 예: "08:00", "20:00", "필요 시"

  factory ScheduleEntry.fromJson(Map<String, dynamic> json) {
    final slot = ScheduleSlot.fromValue(json['slot'] as String);
    return ScheduleEntry(
      slot: slot,
      timeLabel: (json['time'] as String?) ?? slot.defaultTimeLabel,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'slot': slot.value,
      'time': timeLabel,
    };
  }
}

/// 약품/수액 모델 (`medications` 테이블)
class Medication {
  const Medication({
    required this.id,
    required this.petId,
    required this.name,
    required this.type,
    required this.dosageAmount,
    required this.dosageUnit,
    required this.stockRemaining,
    required this.scheduleTimes,
  });

  final String id;
  final String petId;
  final String name;
  final MedicationType type;
  final double dosageAmount;
  final String dosageUnit;
  final double stockRemaining;
  final List<ScheduleEntry> scheduleTimes;

  /// 하루 정기 투약 횟수 (수시 제외)
  int get scheduledDosesPerDay =>
      scheduleTimes.where((entry) => entry.slot.isScheduled).length;

  /// 표시용 1회 투여량 문자열 (예: "2.5 IU", "100 ml", "1 정")
  String get formattedDosage =>
      '${_formatNumber(dosageAmount)} $dosageUnit';

  /// 표시용 남은 재고 문자열
  String get formattedStock =>
      '${_formatNumber(stockRemaining)} $dosageUnit';

  Medication copyWith({
    String? id,
    String? petId,
    String? name,
    MedicationType? type,
    double? dosageAmount,
    String? dosageUnit,
    double? stockRemaining,
    List<ScheduleEntry>? scheduleTimes,
  }) {
    return Medication(
      id: id ?? this.id,
      petId: petId ?? this.petId,
      name: name ?? this.name,
      type: type ?? this.type,
      dosageAmount: dosageAmount ?? this.dosageAmount,
      dosageUnit: dosageUnit ?? this.dosageUnit,
      stockRemaining: stockRemaining ?? this.stockRemaining,
      scheduleTimes: scheduleTimes ?? this.scheduleTimes,
    );
  }

  factory Medication.fromJson(Map<String, dynamic> json) {
    final rawSchedules = (json['schedule_times'] as List<dynamic>? ?? []);
    return Medication(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      name: json['name'] as String,
      type: MedicationType.fromValue(json['type'] as String),
      dosageAmount: (json['dosage_amount'] as num).toDouble(),
      dosageUnit: json['dosage_unit'] as String,
      stockRemaining: (json['stock_remaining'] as num).toDouble(),
      scheduleTimes: rawSchedules
          .map((e) => ScheduleEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'pet_id': petId,
      'name': name,
      'type': type.value,
      'dosage_amount': dosageAmount,
      'dosage_unit': dosageUnit,
      'stock_remaining': stockRemaining,
      'schedule_times': scheduleTimes.map((e) => e.toJson()).toList(),
    };
  }

  static String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }
}
