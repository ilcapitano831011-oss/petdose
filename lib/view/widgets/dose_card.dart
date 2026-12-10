import 'package:material_ui/material_ui.dart';

import '../../core/models/today_dose_item.dart';
import '../../data/models/models.dart';
import '../theme/app_theme.dart';

/// 원페이지 초간결 원탭 투약·수액 카드 (Apple Health + Streaks 대형 버튼)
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
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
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
              _TypeGlyph(type: med.type),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${med.name} · ${med.formattedDosage}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: completed
                          ? AppColors.emeraldDark
                          : AppColors.textPrimary,
                      letterSpacing: -0.2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  if (completed && log != null)
                    Text(
                      '${UiDateFormatter.formatTime(log.administeredAt)} · ${log.loggedByNickname} 완료${log.injectionSite != null ? ' · ${log.injectionSite!.labelKo}' : ''} · 잔여 ${med.formattedStock}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.emeraldDark,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  else if (med.type.requiresInjectionSite &&
                      item.recommendedSite != null)
                    Text(
                      '다음 추천: ${item.recommendedSite!.labelKo} · 잔여 ${med.formattedStock}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: item.isLowStock
                            ? AppColors.coralDark
                            : AppColors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  else
                    Text(
                      '잔여 ${med.formattedStock}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            item.isLowStock ? FontWeight.w700 : FontWeight.w500,
                        color: item.isLowStock
                            ? AppColors.coralDark
                            : AppColors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            if (!completed) ...[
              const SizedBox(width: 12),
              FilledButton(
                onPressed: onCompleteTap,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.textPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  minimumSize: const Size(68, 44),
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
            ],
          ],
        ),
      ),
    );
  }
}

class _TypeGlyph extends StatelessWidget {
  const _TypeGlyph({required this.type});

  final MedicationType type;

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
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 20, color: AppColors.textSecondary),
    );
  }
}
