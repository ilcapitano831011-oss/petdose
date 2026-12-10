import 'package:material_ui/material_ui.dart';

import '../../core/models/today_dose_item.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';
import 'pet_silhouette_map.dart';

/// 홈 화면에서 주사/피하수액 카드의 [완료] 버튼을 눌렀을 때 열리는 원탭 부위 선택 + '부음/피하기' 설정 시트
class InjectionSitePickerSheet extends StatelessWidget {
  const InjectionSitePickerSheet({
    super.key,
    required this.controller,
    required this.item,
    required this.onConfirmSite,
  });

  final AppStateController controller;
  final TodayDoseItem item;
  final ValueChanged<InjectionSite> onConfirmSite;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final pet = controller.selectedPet;
        final avoided = controller.selectedPetAvoidedSites;
        final recommended =
            controller.getRecommendedSiteForMedication(item.medication.id);

        return SafeArea(
          child: SingleChildScrollView(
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
                Text(
                  '${item.medication.name} · ${item.medication.formattedDosage}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  '실루엣 위 부위를 탭하면 바로 투약이 완료돼요.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
                          avoided.isNotEmpty
                              ? '부음/피하기 부위를 제외하고 ${recommended.labelKo}를 추천해요.'
                              : item.lastInjectionSite != null
                                  ? '직전(${item.lastInjectionSite!.labelKo}) 반대쪽인 ${recommended.labelKo}를 추천해요.'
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
                  avoidedSites: avoided,
                  height: 245,
                  onSiteTap: (site) {
                    Navigator.of(context).pop();
                    onConfirmSite(site);
                  },
                ),
                const SizedBox(height: 12),
                // 부음/아픈 부위 피하기 원탭 토글
                const Text(
                  '부음·아픈 부위 피하기 (체크 시 자동 추천 제외)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final site in InjectionSite.values)
                      FilterChip(
                        key: ValueKey('avoid_site_chip_${site.value}'),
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
      },
    );
  }
}
