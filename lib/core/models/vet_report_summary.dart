import '../../data/models/models.dart';

/// 약품별 30일 투약 이행 통계
class MedicationAdherenceStat {
  const MedicationAdherenceStat({
    required this.medication,
    required this.completedCount,
    required this.expectedCount,
  });

  final Medication medication;
  final int completedCount;
  final int expectedCount;

  double get adherenceRate =>
      expectedCount == 0 ? 1.0 : (completedCount / expectedCount).clamp(0.0, 1.0);

  int get adherencePercent => (adherenceRate * 100).round();
}

/// 수의사 제출용 최근 30일 요약 리포트 모델
class VetReportSummary {
  const VetReportSummary({
    required this.pet,
    required this.periodStart,
    required this.periodEnd,
    required this.overallAdherenceRate,
    required this.totalCompletedDoses,
    required this.totalExpectedDoses,
    required this.medicationStats,
    required this.injectionSiteCounts,
    required this.lastInjectionLog,
    required this.recommendedNextSite,
    required this.symptomTagCounts,
    required this.recentNotes,
    this.recentDoseLogs = const [],
    this.medicationNameById = const {},
    this.recentVitals = const [],
  });

  final Pet pet;
  final DateTime periodStart;
  final DateTime periodEnd;
  final double overallAdherenceRate; // 0.0 ~ 1.0
  final int totalCompletedDoses;
  final int totalExpectedDoses;
  final List<MedicationAdherenceStat> medicationStats;
  final Map<InjectionSite, int> injectionSiteCounts;
  final DoseLog? lastInjectionLog;
  final InjectionSite recommendedNextSite;
  final Map<SymptomTag, int> symptomTagCounts;
  final List<ObservationNote> recentNotes;
  final List<DoseLog> recentDoseLogs;
  final Map<String, String> medicationNameById;
  final List<VitalRecord> recentVitals;

  int get overallAdherencePercent => (overallAdherenceRate * 100).round();

  int get totalInjectionCount =>
      injectionSiteCounts.values.fold(0, (sum, count) => sum + count);
}
