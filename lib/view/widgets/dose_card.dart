import 'package:material_ui/material_ui.dart';

import '../../core/models/today_dose_item.dart';
import '../../data/models/models.dart';
import '../theme/app_theme.dart';

/// Apple Health / Cal AI 스타일의 원탭 투약·수액 카드
class DoseCard extends StatelessWidget {
  const DoseCard({
    super.key,
    required this.item,
    required this.onCompleteTap,
  });

  final TodayDoseItem item;
  final VoidCallback onCompleteTap;

  @override
  Widget build(BuildContext context) {
    final med = item.medication;
    final completed = item.isCompleted;
    final log = item.completedLog;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: completed ? AppColors.emeraldSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: completed ? AppColors.emeraldBorder : AppColors.border,
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _MedicationTypeIcon(
              type: med.type,
              isCompleted: completed,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          med.name,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            decoration: completed
                                ? TextDecoration.none
                                : TextDecoration.none,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (item.isLowStock) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.coralSoft,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.coralBorder),
                          ),
                          child: const Text(
                            '재고 부족',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.coralDark,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        med.formattedDosage,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const Text(
                        '·',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textTertiary,
                        ),
                      ),
                      Text(
                        '잔여 ${med.formattedStock}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: item.isLowStock
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: item.isLowStock
                              ? AppColors.coralDark
                              : AppColors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (completed && log != null)
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 14,
                              color: AppColors.emeraldDark,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${UiDateFormatter.formatTime(log.administeredAt)} · ${log.loggedByNickname} 완료',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.emeraldDark,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        if (log.injectionSite != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border:
                                  Border.all(color: AppColors.emeraldBorder),
                            ),
                            child: Text(
                              log.injectionSite!.labelKo,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.emeraldDark,
                              ),
                            ),
                          ),
                      ],
                    )
                  else if (med.type.requiresInjectionSite &&
                      item.recommendedSite != null)
                    Row(
                      children: [
                        const Icon(
                          Icons.my_location_rounded,
                          size: 13,
                          color: AppColors.medicalBlue,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '추천 부위: ${item.recommendedSite!.labelKo}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.medicalBlue,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      item.scheduleEntry.timeLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textTertiary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (completed)
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.emerald,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              )
            else
              FilledButton(
                onPressed: onCompleteTap,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.textPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  minimumSize: const Size(68, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  med.type.requiresInjectionSite ? '부위·완료' : '완료',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MedicationTypeIcon extends StatelessWidget {
  const _MedicationTypeIcon({
    required this.type,
    required this.isCompleted,
  });

  final MedicationType type;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color bgColor;
    final Color iconColor;

    if (isCompleted) {
      bgColor = Colors.white;
      iconColor = AppColors.emeraldDark;
    } else {
      switch (type) {
        case MedicationType.pill:
          bgColor = AppColors.surfaceSubtle;
          iconColor = AppColors.textPrimary;
        case MedicationType.injection:
          bgColor = AppColors.medicalBlueSoft;
          iconColor = AppColors.medicalBlue;
        case MedicationType.fluid:
          bgColor = AppColors.medicalBlueSoft;
          iconColor = AppColors.medicalBlue;
      }
    }

    switch (type) {
      case MedicationType.pill:
        icon = Icons.medication_rounded;
      case MedicationType.injection:
        icon = Icons.vaccines_rounded;
      case MedicationType.fluid:
        icon = Icons.water_drop_rounded;
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, size: 22, color: iconColor),
    );
  }
}
