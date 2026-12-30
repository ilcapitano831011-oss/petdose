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

/// 투약 반복 주기 유형 (`daily`: 매일, `every_n_days`: 격일/N일 간격, `specific_weekdays`: 특정 요일)
enum RecurrenceType {
  daily('daily', '매일'),
  everyNDays('every_n_days', 'N일 간격'),
  specificWeekdays('specific_weekdays', '요일 지정');

  const RecurrenceType(this.value, this.labelKo);

  final String value;
  final String labelKo;

  static RecurrenceType fromValue(String? value) {
    for (final type in RecurrenceType.values) {
      if (type.value == value) return type;
    }
    return RecurrenceType.daily;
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
    this.recurrenceType = RecurrenceType.daily,
    this.intervalDays = 1,
    this.weekdays = const [1, 2, 3, 4, 5, 6, 7],
    this.startDate,
  });

  final String id;
  final String petId;
  final String name;
  final MedicationType type;
  final double dosageAmount;
  final String dosageUnit;
  final double stockRemaining;
  final List<ScheduleEntry> scheduleTimes;

  /// 반복 주기 설정 (기본: 매일)
  final RecurrenceType recurrenceType;

  /// `everyNDays`일 때 간격 일수 (예: 2 = 격일, 3 = 3일마다)
  final int intervalDays;

  /// `specificWeekdays`일 때 투약 요일 (`DateTime.monday`=1 ~ `DateTime.sunday`=7)
  final List<int> weekdays;

  /// `everyNDays` 기준 시작 날짜 (미지정 시 2026-01-01 기준)
  final DateTime? startDate;

  /// 투약일 하루 정기 투약 횟수 (수시 제외)
  int get scheduledDosesPerDay =>
      scheduleTimes.where((entry) => entry.slot.isScheduled).length;

  /// 반복 주기를 반영한 1일 평균 정기 투약 횟수 (재고 카운트다운용)
  double get averageDailyScheduledDoses {
    final perScheduledDay = scheduledDosesPerDay;
    if (perScheduledDay <= 0) return 0;
    switch (recurrenceType) {
      case RecurrenceType.daily:
        return perScheduledDay.toDouble();
      case RecurrenceType.everyNDays:
        final step = intervalDays < 1 ? 1 : intervalDays;
        return perScheduledDay / step;
      case RecurrenceType.specificWeekdays:
        final activeDays = weekdays.toSet().where((d) => d >= 1 && d <= 7).length;
        if (activeDays == 0) return 0;
        return perScheduledDay * (activeDays / 7.0);
    }
  }

  /// 특정 날짜에 이 약품의 정기 투약이 예정되어 있는지 판정 (수시 약품은 항상 true)
  bool isScheduledOn(DateTime date) {
    if (scheduledDosesPerDay == 0) return true; // 수시(PRN) 약품
    switch (recurrenceType) {
      case RecurrenceType.daily:
        return true;
      case RecurrenceType.everyNDays:
        final step = intervalDays < 1 ? 1 : intervalDays;
        final anchor = startDate != null
            ? DateTime(startDate!.year, startDate!.month, startDate!.day)
            : DateTime(2026, 1, 1);
        final target = DateTime(date.year, date.month, date.day);
        final diffDays = target.difference(anchor).inDays;
        return diffDays % step == 0;
      case RecurrenceType.specificWeekdays:
        if (weekdays.isEmpty) return true;
        return weekdays.contains(date.weekday);
    }
  }

  /// UI 표시용 반복 주기 라벨 (매일인 경우 빈 문자열 반환해 간결함 유지)
  String get recurrenceBadgeKo {
    switch (recurrenceType) {
      case RecurrenceType.daily:
        return '';
      case RecurrenceType.everyNDays:
        return intervalDays == 2 ? '격일' : '$intervalDays일마다';
      case RecurrenceType.specificWeekdays:
        const labels = ['', '월', '화', '수', '목', '금', '토', '일'];
        final sorted = weekdays.toSet().where((d) => d >= 1 && d <= 7).toList()
          ..sort();
        if (sorted.length == 7 || sorted.isEmpty) return '';
        return sorted.map((d) => labels[d]).join('·');
    }
  }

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
    RecurrenceType? recurrenceType,
    int? intervalDays,
    List<int>? weekdays,
    DateTime? startDate,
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
      recurrenceType: recurrenceType ?? this.recurrenceType,
      intervalDays: intervalDays ?? this.intervalDays,
      weekdays: weekdays ?? this.weekdays,
      startDate: startDate ?? this.startDate,
    );
  }

  factory Medication.fromJson(Map<String, dynamic> json) {
    final rawSchedules = (json['schedule_times'] as List<dynamic>? ?? []);
    final rawWeekdays = (json['weekdays'] as List<dynamic>?);
    final rawStartDate = json['start_date'] as String?;
    return Medication(
      id: json['id'] as String,
      petId: json['pet_id'] as String,
      name: json['name'] as String,
      type: MedicationType.fromValue(json['type'] as String),
      dosageAmount: (json['dosage_amount'] as num).toDouble(),
      dosageUnit: json['dosage_unit'] as String,
      stockRemaining: (json['stock_remaining'] as num).toDouble(),
      scheduleTimes: rawSchedules
          .map((e) => ScheduleEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      recurrenceType:
          RecurrenceType.fromValue(json['recurrence_type'] as String?),
      intervalDays: (json['interval_days'] as num?)?.toInt() ?? 1,
      weekdays: rawWeekdays != null
          ? rawWeekdays.map((e) => (e as num).toInt()).toList()
          : const [1, 2, 3, 4, 5, 6, 7],
      startDate: rawStartDate != null ? DateTime.tryParse(rawStartDate) : null,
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
      'recurrence_type': recurrenceType.value,
      'interval_days': intervalDays,
      'weekdays': weekdays,
      if (startDate != null) 'start_date': startDate!.toIso8601String(),
    };
  }

  static String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }
}
