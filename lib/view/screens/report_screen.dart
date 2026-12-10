import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 수의사 제출용 1페이지 요약 리포트 화면.
/// 최근 30일간 투약 이행률(%), 주사 부위 분포, 특이사항 원탭 태그, PDF 저장/공유 버튼을 제공한다.
class ReportScreen extends StatelessWidget {
  const ReportScreen({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  Widget build(BuildContext context) {
    final summary = controller.reportSummary;
    final pet = summary.pet;

    return Scaffold(
      appBar: AppBar(
        title: const Text('수의사 리포트'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => _showPdfPreviewNotice(context, summary),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
              label: const Text(
                'PDF 저장/공유',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.textPrimary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // 1. 리포트 메타 헤더 (반려동물 정보 + 최근 30일 기간)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    pet.species == PetSpecies.dog
                        ? Icons.pets_rounded
                        : Icons.cruelty_free_rounded,
                    color: AppColors.textPrimary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${pet.name} (${pet.species.labelKo} · ${pet.weightKg.toStringAsFixed(1)}kg)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '최근 30일 요약 · ${UiDateFormatter.formatPeriod(summary.periodStart, summary.periodEnd)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. 최근 30일 투약 이행률(%) 핵심 지표 카드
          _AdherenceSummaryCard(summary: summary),
          const SizedBox(height: 14),

          // 3. 최근 30일 주사·피하수액 부위 분포 카드
          _InjectionDistributionCard(summary: summary),
          const SizedBox(height: 14),

          // 4. 특이사항 메모 (원탭 태그 기록 & 최근 내역)
          _SymptomObservationCard(
            summary: summary,
            onTapTag: controller.addObservationNote,
            onDeleteNote: controller.removeObservationNote,
          ),
        ],
      ),
    );
  }

  void _showPdfPreviewNotice(
    BuildContext context,
    VetReportSummary summary,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.picture_as_pdf_rounded, color: AppColors.textPrimary),
              SizedBox(width: 8),
              Text(
                '1페이지 수의사 PDF 리포트',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${summary.pet.name}의 최근 30일 기록이 1페이지 PDF로 정리될 예정이에요.',
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '• 30일 이행률: ${summary.overallAdherencePercent}% (${summary.totalCompletedDoses}/${summary.totalExpectedDoses}회)',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '• 주사/수액 기록: 총 ${summary.totalInjectionCount}회',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '• 특이사항 메모: ${summary.recentNotes.length}건',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '실제 PDF 생성 및 공유 시트는 Phase 3에서 `pdf` 패키지로 연결됩니다.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.textPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('확인'),
            ),
          ],
        );
      },
    );
  }
}

class _AdherenceSummaryCard extends StatelessWidget {
  const _AdherenceSummaryCard({required this.summary});

  final VetReportSummary summary;

  @override
  Widget build(BuildContext context) {
    final percent = summary.overallAdherencePercent;
    final isHigh = percent >= 85;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                '최근 30일 투약 이행률',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isHigh ? AppColors.emeraldSoft : AppColors.coralSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isHigh ? '안정적 관리' : '복약 주의 필요',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color:
                        isHigh ? AppColors.emeraldDark : AppColors.coralDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$percent%',
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                  color: isHigh ? AppColors.emeraldDark : AppColors.coralDark,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${summary.totalCompletedDoses} / ${summary.totalExpectedDoses}회 완료',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (summary.medicationStats.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 14),
            for (int i = 0; i < summary.medicationStats.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _MedicationAdherenceRow(stat: summary.medicationStats[i]),
            ],
          ],
        ],
      ),
    );
  }
}

class _MedicationAdherenceRow extends StatelessWidget {
  const _MedicationAdherenceRow({required this.stat});

  final MedicationAdherenceStat stat;

  @override
  Widget build(BuildContext context) {
    final pct = stat.adherencePercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                stat.medication.name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '$pct% (${stat.completedCount}/${stat.expectedCount})',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: stat.adherenceRate,
            minHeight: 6,
            backgroundColor: AppColors.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(
              pct >= 85 ? AppColors.emerald : AppColors.coral,
            ),
          ),
        ),
      ],
    );
  }
}

class _InjectionDistributionCard extends StatelessWidget {
  const _InjectionDistributionCard({required this.summary});

  final VetReportSummary summary;

  @override
  Widget build(BuildContext context) {
    final total = summary.totalInjectionCount;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '주사·피하수액 부위 분포 (30일)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '총 $total회',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (total == 0)
            const Text(
              '최근 30일간 기록된 주사 또는 피하수액 이력이 없어요.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            )
          else
            Column(
              children: [
                for (int i = 0; i < InjectionSite.values.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _SiteBarRow(
                    site: InjectionSite.values[i],
                    count:
                        summary.injectionSiteCounts[InjectionSite.values[i]] ??
                            0,
                    total: total,
                    isRecommendedNext:
                        InjectionSite.values[i] == summary.recommendedNextSite,
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _SiteBarRow extends StatelessWidget {
  const _SiteBarRow({
    required this.site,
    required this.count,
    required this.total,
    required this.isRecommendedNext,
  });

  final InjectionSite site;
  final int count;
  final int total;
  final bool isRecommendedNext;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : count / total;
    final pct = (ratio * 100).round();

    return Row(
      children: [
        SizedBox(
          width: 78,
          child: Text(
            site.labelKo,
            style: TextStyle(
              fontSize: 13,
              fontWeight:
                  isRecommendedNext ? FontWeight.w800 : FontWeight.w600,
              color: isRecommendedNext
                  ? AppColors.emeraldDark
                  : AppColors.textPrimary,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.surfaceSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(
                isRecommendedNext ? AppColors.emerald : AppColors.textPrimary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 68,
          child: Text(
            '$count회 ($pct%)',
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _SymptomObservationCard extends StatelessWidget {
  const _SymptomObservationCard({
    required this.summary,
    required this.onTapTag,
    required this.onDeleteNote,
  });

  final VetReportSummary summary;
  final ValueChanged<SymptomTag> onTapTag;
  final ValueChanged<String> onDeleteNote;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '특이사항 원탭 메모',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '진료 시 수의사에게 공유할 증상을 원탭으로 바로 기록하세요.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in SymptomTag.values)
                ActionChip(
                  key: ValueKey('symptom_tag_${tag.value}'),
                  onPressed: () => onTapTag(tag),
                  backgroundColor: AppColors.background,
                  side: const BorderSide(color: AppColors.border),
                  label: Text(
                    '+ ${tag.labelKo}${summary.symptomTagCounts[tag] != null ? ' (${summary.symptomTagCounts[tag]})' : ''}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 12),
          if (summary.recentNotes.isEmpty)
            const Text(
              '최근 30일간 기록된 특이사항이 없어요.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            )
          else
            Column(
              children: [
                for (final note in summary.recentNotes.take(6))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.coralSoft,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppColors.coralBorder),
                          ),
                          child: Text(
                            note.tag.labelKo,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.coralDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${UiDateFormatter.formatMonthDay(note.recordedAt)} ${UiDateFormatter.formatTime(note.recordedAt)} · ${note.loggedByNickname}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => onDeleteNote(note.id),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppColors.textTertiary,
                          ),
                          visualDensity: VisualDensity.compact,
                          tooltip: '삭제',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
