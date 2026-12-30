import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';
import 'paywall_sheet.dart';
import 'pet_silhouette_map.dart';
import 'vet_qr_share_sheet.dart';

/// [View Layer] 원페이지 하단 통합 '30일 수의사 요약' 카드 (Cal AI 스타일).
/// 93% 원형 이행률 링 + 미니 주사 부위 실루엣 + 원탭 증상 태그 + 실제 1페이지 PDF 저장/공유 버튼을 한 카드에 담는다.
class VetSummaryCard extends StatefulWidget {
  const VetSummaryCard({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  State<VetSummaryCard> createState() => _VetSummaryCardState();
}

class _VetSummaryCardState extends State<VetSummaryCard> {
  bool _isExportingPdf = false;

  Future<void> _handlePdfExport() async {
    final decision = widget.controller.exportPdfDecision;
    if (!decision.isAllowed) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => PaywallSheet(
          controller: widget.controller,
          featureLabel: decision.requiredFeatureLabel,
        ),
      );
      return;
    }

    setState(() => _isExportingPdf = true);
    try {
      await widget.controller.exportVetReportPdf();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('PDF 내보내기 중 문제가 발생했어요. 다시 시도해주세요.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final summary = controller.reportSummary;
    final pet = summary.pet;
    final avoided = controller.selectedPetAvoidedSites;
    final injectables = controller.injectableMedications;
    final primaryInjectable = injectables.isNotEmpty ? injectables.first : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.appBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. 카드 헤더 + 상세 + QR/공유 + PDF 저장/공유 버튼
          Row(
            children: [
              Expanded(
                child: Text(
                  '30일 수의사 요약',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.appTextPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              OutlinedButton(
                key: const ValueKey('vet_detail_button'),
                onPressed: () => _openVetDetailSheet(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.appTextPrimary,
                  side: BorderSide(color: context.appBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: const Text(
                  '상세',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              OutlinedButton.icon(
                key: const ValueKey('vet_qr_share_button'),
                onPressed: () => _openVetQrShareSheet(context),
                icon: const Icon(Icons.qr_code_2_rounded, size: 15),
                label: const Text(
                  'QR',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.appTextPrimary,
                  side: BorderSide(color: context.appBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              const SizedBox(width: 5),
              FilledButton.icon(
                key: const ValueKey('export_pdf_button'),
                onPressed: _isExportingPdf ? null : _handlePdfExport,
                icon: Icon(
                  controller.isPro
                      ? Icons.picture_as_pdf_rounded
                      : Icons.lock_outline_rounded,
                  size: 14,
                ),
                label: Text(
                  _isExportingPdf ? '생성 중...' : 'PDF',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: context.isDarkMode
                      ? AppColors.emerald
                      : AppColors.textPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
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

          // 3. 원탭 특이사항(증상) 태그 (7개 전체 · 오탭 방지 & 1줄 메모 지원)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in SymptomTag.values)
                ActionChip(
                  key: ValueKey('symptom_tag_${tag.value}'),
                  onPressed: () => _openSymptomMemoSheet(context, tag),
                  backgroundColor: context.appBg,
                  side: BorderSide(color: context.appBorder),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  label: Text(
                    '+ ${tag.labelKo}${summary.symptomTagCounts[tag] != null ? ' (${summary.symptomTagCounts[tag]})' : ''}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: context.appTextPrimary,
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
                        '${UiDateFormatter.formatMonthDay(note.recordedAt)} ${UiDateFormatter.formatTime(note.recordedAt)} · ${note.loggedByNickname}${note.memo != null && note.memo!.isNotEmpty ? ' · ${note.memo}' : ''}',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.appTextSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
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

  void _openVetQrShareSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => VetQrShareSheet(
        controller: widget.controller,
        onExportPdf: _handlePdfExport,
      ),
    );
  }

  Future<void> _openSymptomMemoSheet(
    BuildContext context,
    SymptomTag tag,
  ) async {
    final memoController = TextEditingController();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '특이사항 "${tag.labelKo}" 기록',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: ctx.appTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '수의사에게 전달할 1줄 메모를 남기거나 바로 저장할 수 있어요.',
                style: TextStyle(fontSize: 12, color: ctx.appTextSecondary),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('symptom_memo_field'),
                controller: memoController,
                decoration: const InputDecoration(
                  hintText: '예: 아침 식후 10분 뒤 사료 토함 (선택)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('confirm_symptom_save_button'),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.textPrimary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    '증상 기록 저장하기',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final memoText = memoController.text.trim();
    memoController.dispose();
    if (confirmed == true) {
      widget.controller.addObservationNote(
        tag,
        memo: memoText.isEmpty ? null : memoText,
      );
    }
  }

  void _openVetDetailSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _VetDetailSheet(
        controller: widget.controller,
        onExportPdf: _handlePdfExport,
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
        controller: widget.controller,
        initialMedicationId: primaryInjectable?.id,
      ),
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

/// 30일 약품별 투약 이행률 및 최근 투약 타임라인 상세 바텀시트 (수의사 상담용)
class _VetDetailSheet extends StatelessWidget {
  const _VetDetailSheet({
    required this.controller,
    required this.onExportPdf,
  });

  final AppStateController controller;
  final VoidCallback onExportPdf;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final summary = controller.reportSummary;
        final pet = summary.pet;

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.82,
            ),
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
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${pet.name} 30일 투약 상세 기록',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${UiDateFormatter.formatPeriod(summary.periodStart, summary.periodEnd)} · 전체 ${summary.overallAdherencePercent}% (${summary.totalCompletedDoses}/${summary.totalExpectedDoses}회)',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onExportPdf();
                        },
                        icon: Icon(
                          controller.isPro
                              ? Icons.picture_as_pdf_rounded
                              : Icons.lock_outline_rounded,
                          size: 14,
                        ),
                        label: const Text(
                          'PDF 저장',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.textPrimary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 1. 약품별 30일 이행률
                  const Text(
                    '약품별 30일 이행률 및 잔여 재고',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (summary.medicationStats.isEmpty)
                    const Text(
                      '집계된 정기 투약 약품이 없어요.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    )
                  else
                    for (final stat in summary.medicationStats) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${stat.medication.name} (${stat.medication.formattedDosage})',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${stat.adherencePercent}%',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: stat.adherencePercent >= 85
                                        ? AppColors.emeraldDark
                                        : AppColors.coralDark,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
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
                                  stat.adherencePercent >= 85
                                      ? AppColors.emerald
                                      : AppColors.coral,
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '완료 ${stat.completedCount}/${stat.expectedCount}회 · 잔여 ${stat.medication.formattedStock}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  const SizedBox(height: 12),

                  // 2. 최근 투약 타임라인
                  const Text(
                    '최근 투약 기록 (최신 12건)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (summary.recentDoseLogs.isEmpty)
                    const Text(
                      '최근 30일간 완료된 투약 기록이 없어요.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    )
                  else
                    for (final log in summary.recentDoseLogs.take(12))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.emerald,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${summary.medicationNameById[log.medicationId] ?? '약품'}${log.injectionSite != null ? ' · ${log.injectionSite!.labelKo}' : ''}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${UiDateFormatter.formatMonthDay(log.administeredAt)} ${UiDateFormatter.formatTime(log.administeredAt)} · ${log.loggedByNickname}',
                              style: const TextStyle(
                                fontSize: 11,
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
          ),
        );
      },
    );
  }
}
