import '../../data/data.dart';
import '../models/vet_report_summary.dart';
import 'injection_site_service.dart';

/// [Core Layer] 수의사 제출용 최근 30일 요약 리포트 생성 서비스
class ReportService {
  const ReportService({
    required this.repository,
    required this.injectionSiteService,
  });

  final PetDoseRepository repository;
  final InjectionSiteService injectionSiteService;

  static const int reportWindowDays = 30;

  /// 최근 30일간의 투약 이행률, 주사 부위 분포, 특이사항 메모 집계
  VetReportSummary build30DayReport(String petId, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final periodEnd = DateTime(reference.year, reference.month, reference.day, 23, 59, 59);
    final periodStart = DateTime(reference.year, reference.month, reference.day)
        .subtract(const Duration(days: reportWindowDays - 1));

    final pet = repository.getPetById(petId);
    if (pet == null) {
      throw StateError('반려동물을 찾을 수 없습니다: $petId');
    }

    final medications = repository.getMedicationsForPet(petId);
    final allLogs = repository.getDoseLogsForPet(petId);
    final windowLogs = allLogs
        .where((log) =>
            !log.administeredAt.isBefore(periodStart) &&
            !log.administeredAt.isAfter(periodEnd))
        .toList();

    int totalCompleted = 0;
    int totalExpected = 0;
    final medStats = <MedicationAdherenceStat>[];

    for (final med in medications) {
      final dailyExpected = med.scheduledDosesPerDay;
      if (dailyExpected == 0) continue; // 수시(PRN) 약품은 정기 이행률 모수에서 제외

      // 30일 기간 동안 매일 순회하여 격일/특정 요일 약품의 정확한 예정 횟수를 산출
      int expected = 0;
      for (int dayOffset = 0; dayOffset < reportWindowDays; dayOffset++) {
        final day = periodStart.add(Duration(days: dayOffset));
        if (med.isScheduledOn(day)) {
          expected += dailyExpected;
        }
      }
      if (expected == 0) continue;

      final completed = windowLogs
          .where((l) =>
              l.medicationId == med.id && (l.scheduleSlot?.isScheduled ?? true))
          .length;

      totalExpected += expected;
      totalCompleted += completed.clamp(0, expected);

      medStats.add(
        MedicationAdherenceStat(
          medication: med,
          completedCount: completed,
          expectedCount: expected,
        ),
      );
    }

    final overallRate = totalExpected == 0
        ? 1.0
        : (totalCompleted / totalExpected).clamp(0.0, 1.0);

    final injectionSiteCounts = injectionSiteService.countSiteDistribution(
      windowLogs,
      since: periodStart,
    );
    final lastInjectionLog =
        injectionSiteService.findLatestInjectionLog(allLogs);
    final recommendedNextSite = injectionSiteService.recommendNextSite(
      lastInjectionLog?.injectionSite,
      avoidedSites: pet.avoidedSites.toSet(),
    );

    final notes = repository
        .getObservationNotesForPet(petId)
        .where((n) => !n.recordedAt.isBefore(periodStart))
        .toList();

    final vitals = repository
        .getVitalRecordsForPet(petId)
        .where((v) => !v.recordedAt.isBefore(periodStart))
        .toList();

    final symptomCounts = <SymptomTag, int>{};
    for (final note in notes) {
      symptomCounts[note.tag] = (symptomCounts[note.tag] ?? 0) + 1;
    }
    for (final log in windowLogs) {
      for (final tag in log.symptomTags) {
        symptomCounts[tag] = (symptomCounts[tag] ?? 0) + 1;
      }
    }

    return VetReportSummary(
      pet: pet,
      periodStart: periodStart,
      periodEnd: periodEnd,
      overallAdherenceRate: overallRate,
      totalCompletedDoses: totalCompleted,
      totalExpectedDoses: totalExpected,
      medicationStats: medStats,
      injectionSiteCounts: injectionSiteCounts,
      lastInjectionLog: lastInjectionLog,
      recommendedNextSite: recommendedNextSite,
      symptomTagCounts: symptomCounts,
      recentNotes: notes,
      recentDoseLogs: windowLogs,
      medicationNameById: {
        for (final med in medications) med.id: med.name,
      },
      recentVitals: vitals,
    );
  }
}
