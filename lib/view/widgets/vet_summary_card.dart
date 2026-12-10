import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';
import 'pet_silhouette_map.dart';

/// [View Layer] 원페이지 하단 통합 '30일 수의사 요약' 카드 (Cal AI 스타일).
/// 93% 원형 이행률 링 + 미니 주사 부위 실루엣 + 원탭 증상 태그 + PDF 저장/공유 버튼을 한 카드에 담는다.
class VetSummaryCard extends StatelessWidget {
  const VetSummaryCard({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  Widget build(BuildContext context) {
    final summary = controller.reportSummary;
    final pet = summary.pet;
    final avoided = controller.selectedPetAvoidedSites;
    final injectables = controller.injectableMedications;
    final primaryInjectable = injectables.isNotEmpty ? injectables.first : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. 카드 헤더 + PDF 저장/공유 버튼
          Row(
            children: [
              const Expanded(
                child: Text(
                  '30일 수의사 요약',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _showPdfPreviewDialog(context, summary),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
                label: const Text(
                  'PDF 저장/공유',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.textPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 2. 좌측 93% 원형 링 KPI + 우측 인터랙티브 미니 주사 부위 실루엣
          Row(
            children: [
              _AdherenceRingBadge(
                percent: summary.overallAdherencePercent,
                rate: summary.overallAdherenceRate,
              ),
              const SizedBox(width: 14),
              Container(width: 1, height: 84, color: AppColors.border),
              const SizedBox(width: 14),
              Expanded(
                child: MiniPetSilhouetteSummary(
                  species: pet.species,
                  recommendedSite: summary.recommendedNextSite,
                  lastUsedSite: summary.lastInjectionLog?.injectionSite,
                  avoidedSites: avoided,
                  onTap: () => _openInjectionDetailSheet(
                    context,
                    primaryInjectable: primaryInjectable,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3. 원탭 특이사항(증상) 태그
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in SymptomTag.values.take(5))
                ActionChip(
                  key: ValueKey('symptom_tag_${tag.value}'),
                  onPressed: () => controller.addObservationNote(tag),
                  backgroundColor: AppColors.background,
                  side: const BorderSide(color: AppColors.border),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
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

          // 4. 최근 기록된 특이사항이 있으면 컴팩트 리스트 노출
          if (summary.recentNotes.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 10),
            for (final note in summary.recentNotes.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.coralSoft,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: AppColors.coralBorder),
                      ),
                      child: Text(
                        note.tag.labelKo,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.coralDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${UiDateFormatter.formatMonthDay(note.recordedAt)} ${UiDateFormatter.formatTime(note.recordedAt)} · ${note.loggedByNickname}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    InkWell(
                      onTap: () => controller.removeObservationNote(note.id),
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  void _openInjectionDetailSheet(
    BuildContext context, {
    required Medication? primaryInjectable,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _InjectionDetailSheet(
        controller: controller,
        initialMedicationId: primaryInjectable?.id,
      ),
    );
  }

  void _showPdfPreviewDialog(BuildContext context, VetReportSummary summary) {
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
              Expanded(
                child: Text(
                  '1페이지 수의사 PDF 리포트',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${summary.pet.name} (${summary.pet.species.labelKo} · ${summary.pet.weightKg.toStringAsFixed(1)}kg)의 최근 30일 요약입니다.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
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
                      '• 30일 투약 이행률: ${summary.overallAdherencePercent}% (${summary.totalCompletedDoses}/${summary.totalExpectedDoses}회)',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '• 주사/피하수액 기록: 총 ${summary.totalInjectionCount}회',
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
                '실제 PDF 파일 저장/공유 시트는 Phase 3에서 `pdf` 패키지로 연결됩니다.',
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

/// Cal AI 스타일 에메랄드 원형 이행률 링
class _AdherenceRingBadge extends StatelessWidget {
  const _AdherenceRingBadge({
    required this.percent,
    required this.rate,
  });

  final int percent;
  final double rate;

  @override
  Widget build(BuildContext context) {
    final ringColor = percent >= 85 ? AppColors.emerald : AppColors.coral;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 78,
          height: 78,
          child: CustomPaint(
            painter: _RingPainter(progress: rate, color: ringColor),
            child: Center(
              child: Text(
                '$percent%',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.6,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          '이행률',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 9) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.surfaceSubtle
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// 미니 실루엣을 탭했을 때 열리는 주사 부위 상세 + 부음/피하기 + 30일 분포 바텀시트
class _InjectionDetailSheet extends StatelessWidget {
  const _InjectionDetailSheet({
    required this.controller,
    this.initialMedicationId,
  });

  final AppStateController controller;
  final String? initialMedicationId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final pet = controller.selectedPet;
        final summary = controller.reportSummary;
        final avoided = controller.selectedPetAvoidedSites;
        final injectables = controller.injectableMedications;
        final med = injectables.isEmpty
            ? null
            : injectables.firstWhere(
                (m) => m.id == initialMedicationId,
                orElse: () => injectables.first,
              );
        final recommended = med != null
            ? controller.getRecommendedSiteForMedication(med.id)
            : summary.recommendedNextSite;
        final latestLog = med != null
            ? controller.getLatestInjectionLogForMedication(med.id)
            : summary.lastInjectionLog;

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '${pet.name} 주사·수액 부위 관리',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  med != null
                      ? '${med.name} · 부위를 탭하면 바로 기록되고, 아래에서 부은 부위를 제외할 수 있어요.'
                      : '아픈 부위를 미리 피하기로 체크해두면 추천 시 자동으로 건너뜁니다.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                PetSilhouetteMap(
                  species: pet.species,
                  recommendedSite: recommended,
                  lastUsedSite: latestLog?.injectionSite,
                  avoidedSites: avoided,
                  siteCounts: summary.injectionSiteCounts,
                  height: 265,
                  onSiteTap: (site) {
                    if (med != null) {
                      Navigator.of(context).pop();
                      controller.recordQuickInjection(
                        medicationId: med.id,
                        site: site,
                      );
                    }
                  },
                ),
                const SizedBox(height: 14),
                const Text(
                  '부음·통증 부위 피하기 (빨간 점으로 표시)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final site in InjectionSite.values)
                      FilterChip(
                        key: ValueKey('detail_avoid_${site.value}'),
                        label: Text(site.labelKo),
                        selected: avoided.contains(site),
                        onSelected: (_) => controller.toggleAvoidedSite(site),
                        selectedColor: AppColors.coralSoft,
                        checkmarkColor: AppColors.coralDark,
                        side: BorderSide(
                          color: avoided.contains(site)
                              ? AppColors.coral
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: avoided.contains(site)
                              ? AppColors.coralDark
                              : AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  '최근 30일 부위별 분포',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                for (final site in InjectionSite.values) ...[
                  _MiniDistRow(
                    site: site,
                    count: summary.injectionSiteCounts[site] ?? 0,
                    total: summary.totalInjectionCount,
                    isAvoided: avoided.contains(site),
                    isRecommended: site == recommended,
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniDistRow extends StatelessWidget {
  const _MiniDistRow({
    required this.site,
    required this.count,
    required this.total,
    required this.isAvoided,
    required this.isRecommended,
  });

  final InjectionSite site;
  final int count;
  final int total;
  final bool isAvoided;
  final bool isRecommended;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : count / total;
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            site.labelKo,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isAvoided
                  ? AppColors.coralDark
                  : isRecommended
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
              minHeight: 7,
              backgroundColor: AppColors.surfaceSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(
                isAvoided
                    ? AppColors.coral
                    : isRecommended
                        ? AppColors.emerald
                        : AppColors.textPrimary,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '$count회',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
