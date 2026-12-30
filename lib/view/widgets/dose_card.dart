import 'package:material_ui/material_ui.dart';

import '../../core/models/today_dose_item.dart';
import '../../data/models/models.dart';
import '../theme/app_theme.dart';

/// 원페이지 초간결 원탭 투약·수액 카드 (Apple Health + Streaks 대형 버튼)
/// - 미완료: [완료] 탭으로 원탭 완료, [완료] 길게 누르기로 상세 완료(실제 투여량·시각·메모)
/// - 지연(예정 시각 경과): 앰버 테두리 및 '지연' 배지 표시
/// - 우측 [⋯] 아이콘으로 재고 보충·약품 수정 직관적 진입
/// - 완료: 우측 [취소] 아이콘으로 언제든 실행 취소 & 재고 복원 가능
class DoseCard extends StatelessWidget {
  const DoseCard({
    super.key,
    required this.item,
    required this.onCompleteTap,
    this.onDetailCompleteTap,
    this.onManageTap,
    this.onUndoTap,
  });

  final TodayDoseItem item;
  final VoidCallback onCompleteTap;
  final VoidCallback? onDetailCompleteTap;
  final VoidCallback? onManageTap;
  final VoidCallback? onUndoTap;

  @override
  Widget build(BuildContext context) {
    final med = item.medication;
    final completed = item.isCompleted;
    final overdue = item.isOverdue && !completed;
    final log = item.completedLog;
    final isDark = context.isDarkMode;
    final customTimePrefix = item.scheduleEntry.slot.isScheduled &&
            item.scheduleEntry.timeLabel !=
                item.scheduleEntry.slot.defaultTimeLabel
        ? '${item.scheduleEntry.timeLabel} · '
        : '';
    final recurrenceBadge = med.recurrenceBadgeKo;

    final cardBg = completed
        ? (isDark ? const Color(0xFF0E2A22) : AppColors.emeraldSoft)
        : overdue
            ? (isDark ? const Color(0xFF2B2112) : AppColors.amberSoft)
            : context.appSurface;
    final cardBorder = completed
        ? (isDark ? AppColors.emeraldDark : AppColors.emeraldBorder)
        : overdue
            ? (isDark ? AppColors.amberDark : AppColors.amberBorder)
            : context.appBorder;
    final completedTextColor =
        isDark ? const Color(0xFF6EE7B7) : AppColors.emeraldDark;

    final actualDoseText = (log?.actualDosage != null &&
            log!.actualDosage != med.dosageAmount)
        ? ' · 실투여 ${log.actualDosage == log.actualDosage!.roundToDouble() ? log.actualDosage!.toInt() : log.actualDosage!.toStringAsFixed(1)} ${med.dosageUnit}'
        : '';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: cardBorder,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onManageTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                if (completed)
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.emerald,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  )
                else
                  _TypeGlyph(type: med.type, overdue: overdue),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${med.name} · ${med.formattedDosage}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: completed
                                    ? completedTextColor
                                    : context.appTextPrimary,
                                letterSpacing: -0.2,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (overdue) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.amber,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: const Text(
                                '지연',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                          if (recurrenceBadge.isNotEmpty) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: context.appSurfaceSubtle,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                recurrenceBadge,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: context.appTextSecondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      if (completed && log != null)
                        Text(
                          '${UiDateFormatter.formatTime(log.administeredAt)} · ${log.loggedByNickname} 완료${log.injectionSite != null ? ' · ${log.injectionSite!.labelKo}' : ''}$actualDoseText · 잔여 ${med.formattedStock}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: completedTextColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      else if (med.type.requiresInjectionSite &&
                          item.recommendedSite != null)
                        Text(
                          '$customTimePrefix다음 추천: ${item.recommendedSite!.labelKo} · 잔여 ${med.formattedStock}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: item.isLowStock
                                ? AppColors.coralDark
                                : context.appTextSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      else
                        Text(
                          '$customTimePrefix잔여 ${med.formattedStock}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: item.isLowStock
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: item.isLowStock
                                ? AppColors.coralDark
                                : context.appTextSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (completed &&
                          log?.memo != null &&
                          log!.memo!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '메모: ${log.memo}',
                          style: TextStyle(
                            fontSize: 11,
                            color: completedTextColor.withValues(alpha: 0.85),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                if (onManageTap != null)
                  IconButton(
                    key: ValueKey('manage_med_${item.itemKey}'),
                    onPressed: onManageTap,
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 18,
                      color: completed
                          ? completedTextColor
                          : context.appTextSecondary,
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 36,
                    ),
                    tooltip: '재고 보충 및 약품 수정',
                  ),
                if (!completed) ...[
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: onCompleteTap,
                    onLongPress: onDetailCompleteTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: overdue
                          ? AppColors.amberDark
                          : (isDark ? AppColors.emerald : AppColors.textPrimary),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      minimumSize: const Size(62, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '완료',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ] else if (onUndoTap != null) ...[
                  IconButton(
                    key: ValueKey('undo_dose_${item.itemKey}'),
                    onPressed: onUndoTap,
                    icon: Icon(
                      Icons.undo_rounded,
                      size: 18,
                      color: completedTextColor,
                    ),
                    visualDensity: VisualDensity.compact,
                    tooltip: '투약 기록 취소',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TypeGlyph extends StatelessWidget {
  const _TypeGlyph({
    required this.type,
    this.overdue = false,
  });

  final MedicationType type;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    switch (type) {
      case MedicationType.pill:
        icon = Icons.medication_outlined;
      case MedicationType.injection:
        icon = Icons.vaccines_outlined;
      case MedicationType.fluid:
        icon = Icons.water_drop_outlined;
    }

    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: overdue
            ? AppColors.amber.withValues(alpha: 0.18)
            : context.appSurfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        icon,
        size: 20,
        color: overdue ? AppColors.amberDark : context.appTextSecondary,
      ),
    );
  }
}
