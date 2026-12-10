import 'package:material_ui/material_ui.dart';

import '../../core/models/today_dose_item.dart';
import '../../data/models/models.dart';
import '../theme/app_theme.dart';
import 'pet_silhouette_map.dart';

/// 홈 화면에서 주사/피하수액 카드의 [부위·완료] 버튼을 눌렀을 때 열리는 원탭 부위 선택 바텀시트
class InjectionSitePickerSheet extends StatelessWidget {
  const InjectionSitePickerSheet({
    super.key,
    required this.pet,
    required this.item,
    required this.onConfirmSite,
  });

  final Pet pet;
  final TodayDoseItem item;
  final ValueChanged<InjectionSite> onConfirmSite;

  @override
  Widget build(BuildContext context) {
    final recommended = item.recommendedSite ?? InjectionSite.leftShoulder;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
                        item.medication.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.scheduleEntry.slot.labelKo} · ${item.medication.formattedDosage} · 부위를 탭하면 바로 완료돼요',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.emeraldSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.emeraldBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: AppColors.emeraldDark,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.lastInjectionSite != null
                          ? '직전(${item.lastInjectionSite!.labelKo})의 반대쪽인 ${recommended.labelKo}를 추천해요.'
                          : '첫 기록으로 ${recommended.labelKo} 부위를 추천해요.',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.emeraldDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            PetSilhouetteMap(
              species: pet.species,
              recommendedSite: recommended,
              lastUsedSite: item.lastInjectionSite,
              height: 255,
              onSiteTap: (site) {
                Navigator.of(context).pop();
                onConfirmSite(site);
              },
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onConfirmSite(recommended);
                },
                icon: const Icon(Icons.check_rounded, size: 20),
                label: Text(
                  '추천 부위(${recommended.labelKo})로 바로 완료',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
