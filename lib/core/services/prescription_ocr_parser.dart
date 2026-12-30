import '../../data/models/models.dart';

/// 처방전/약봉투 텍스트 OCR 파싱 결과
class ParsedPrescriptionMedication {
  const ParsedPrescriptionMedication({
    required this.name,
    required this.type,
    required this.dosageAmount,
    required this.dosageUnit,
    required this.stockRemaining,
    required this.slots,
    this.recurrenceType = RecurrenceType.daily,
    this.intervalDays = 1,
  });

  final String name;
  final MedicationType type;
  final double dosageAmount;
  final String dosageUnit;
  final double stockRemaining;
  final Set<ScheduleSlot> slots;
  final RecurrenceType recurrenceType;
  final int intervalDays;
}

/// [Core Layer] 동물병원 약봉투/처방전 OCR 텍스트 자동 파서.
/// 예: "베트메딘 1.25mg 1회 0.5정 1일 2회 14일분" 또는 "하트만 피하수액 100ml 격일 10회분"
class PrescriptionOcrParser {
  const PrescriptionOcrParser();

  ParsedPrescriptionMedication? parse(String rawText) {
    final cleaned = rawText.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) return null;

    // 1. 유형 추정
    final lower = cleaned.toLowerCase();
    final MedicationType type;
    if (cleaned.contains('수액') ||
        cleaned.contains('하트만') ||
        cleaned.contains('생리식염수') ||
        cleaned.contains('피하')) {
      type = MedicationType.fluid;
    } else if (cleaned.contains('인슐린') ||
        cleaned.contains('캐닌슐린') ||
        cleaned.contains('란투스') ||
        cleaned.contains('주사') ||
        lower.contains('iu')) {
      type = MedicationType.injection;
    } else {
      type = MedicationType.pill;
    }

    // 2. 1회 투여량 및 단위 추출 (예: "1회 0.5정", "2.5 IU", "100ml")
    double dosageAmount = switch (type) {
      MedicationType.pill => 1.0,
      MedicationType.injection => 2.5,
      MedicationType.fluid => 100.0,
    };
    String dosageUnit = type.defaultUnit;

    final dosePattern = RegExp(
      r'(?:1회\s*)?(\d+(?:\.\d+)?)\s*(정|알|캡슐|포|ml|mL|ML|IU|iu|단위|방울)',
    );
    final doseMatch = dosePattern.firstMatch(cleaned);
    if (doseMatch != null) {
      dosageAmount = double.tryParse(doseMatch.group(1)!) ?? dosageAmount;
      final rawUnit = doseMatch.group(2)!;
      dosageUnit = switch (rawUnit.toLowerCase()) {
        'ml' => 'ml',
        'iu' || '단위' => 'IU',
        '알' => '정',
        _ => rawUnit,
      };
    }

    // 3. 1일 횟수 추출 (예: "1일 2회", "하루 3번", "아침/저녁", "필요 시")
    Set<ScheduleSlot> slots = {ScheduleSlot.morning, ScheduleSlot.evening};
    final freqMatch = RegExp(r'(?:1일|하루)\s*(\d+)\s*(?:회|번)').firstMatch(cleaned);
    if (cleaned.contains('필요') || cleaned.contains('수시') || lower.contains('prn')) {
      slots = {ScheduleSlot.prn};
    } else if (freqMatch != null) {
      final freq = int.tryParse(freqMatch.group(1)!) ?? 2;
      slots = switch (freq) {
        1 => {ScheduleSlot.morning},
        2 => {ScheduleSlot.morning, ScheduleSlot.evening},
        >= 3 => {ScheduleSlot.morning, ScheduleSlot.noon, ScheduleSlot.evening},
        _ => {ScheduleSlot.morning, ScheduleSlot.evening},
      };
    } else {
      final detected = <ScheduleSlot>{};
      if (cleaned.contains('아침')) detected.add(ScheduleSlot.morning);
      if (cleaned.contains('점심')) detected.add(ScheduleSlot.noon);
      if (cleaned.contains('저녁') || cleaned.contains('취침')) {
        detected.add(ScheduleSlot.evening);
      }
      if (detected.isNotEmpty) slots = detected;
    }

    // 4. 반복 주기 추출 (격일, 2일마다, 3일 간격)
    var recurrenceType = RecurrenceType.daily;
    var intervalDays = 1;
    if (cleaned.contains('격일') || cleaned.contains('이틀')) {
      recurrenceType = RecurrenceType.everyNDays;
      intervalDays = 2;
    } else {
      final intervalMatch =
          RegExp(r'(\d+)\s*일\s*(?:마다|간격|에\s*1회)').firstMatch(cleaned);
      if (intervalMatch != null) {
        final days = int.tryParse(intervalMatch.group(1)!) ?? 1;
        if (days > 1) {
          recurrenceType = RecurrenceType.everyNDays;
          intervalDays = days;
        }
      }
    }

    // 5. 총 일수 또는 총 수량 추출 (예: "14일분", "30일", "총 1000ml", "10회분")
    final dailyDoses = slots.where((s) => s.isScheduled).length;
    double stockRemaining = dosageAmount * (dailyDoses > 0 ? dailyDoses * 14 : 10);

    final totalStockMatch =
        RegExp(r'총\s*(\d+(?:\.\d+)?)\s*(?:정|알|캡슐|포|ml|mL|IU|iu)?')
            .firstMatch(cleaned);
    final daysMatch = RegExp(r'(\d+)\s*일\s*(?:분|치)').firstMatch(cleaned);
    final timesMatch = RegExp(r'(\d+)\s*회\s*분').firstMatch(cleaned);

    if (totalStockMatch != null) {
      stockRemaining = double.tryParse(totalStockMatch.group(1)!) ?? stockRemaining;
    } else if (daysMatch != null) {
      final days = int.tryParse(daysMatch.group(1)!) ?? 14;
      final effectiveDays = recurrenceType == RecurrenceType.everyNDays
          ? (days / intervalDays).ceil()
          : days;
      final doses = effectiveDays * (dailyDoses > 0 ? dailyDoses : 1);
      stockRemaining = (doses * dosageAmount * 100).round() / 100;
    } else if (timesMatch != null) {
      final count = int.tryParse(timesMatch.group(1)!) ?? 10;
      stockRemaining = (count * dosageAmount * 100).round() / 100;
    }

    // 6. 약품명 추출 (용량/횟수 패턴 앞부분 토큰 정리)
    var candidateName = cleaned;
    for (final stopPattern in [
      RegExp(r'1회\s*\d'),
      RegExp(r'(?:1일|하루)\s*\d'),
      RegExp(r'\d+(?:\.\d+)?\s*(?:정|알|캡슐|포|ml|mL|IU|iu|단위)'),
      RegExp(r'\d+\s*일\s*(?:분|치)'),
      RegExp(r'격일'),
    ]) {
      final match = stopPattern.firstMatch(candidateName);
      if (match != null && match.start > 0) {
        candidateName = candidateName.substring(0, match.start).trim();
      }
    }
    candidateName = candidateName.replaceAll(RegExp(r'[-:,/]+$'), '').trim();
    if (candidateName.isEmpty) {
      candidateName = switch (type) {
        MedicationType.pill => '처방 알약',
        MedicationType.injection => '처방 주사약',
        MedicationType.fluid => '처방 피하수액',
      };
    }

    return ParsedPrescriptionMedication(
      name: candidateName,
      type: type,
      dosageAmount: dosageAmount,
      dosageUnit: dosageUnit,
      stockRemaining: stockRemaining,
      slots: slots,
      recurrenceType: recurrenceType,
      intervalDays: intervalDays,
    );
  }
}
