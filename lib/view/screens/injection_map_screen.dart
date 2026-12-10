import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';
import '../widgets/pet_silhouette_map.dart';

/// [View Layer] 주사·피하수액 부위 비주얼 맵 화면.
/// 강아지/고양이 실루엣 위에서 4개 부위를 원탭 기록하고 직전 기록 기반 반대쪽 부위를 자동 추천한다.
class InjectionMapScreen extends StatefulWidget {
  const InjectionMapScreen({
    super.key,
    required this.controller,
    required this.onOpenAddMedication,
  });

  final AppStateController controller;
  final VoidCallback onOpenAddMedication;

  @override
  State<InjectionMapScreen> createState() => _InjectionMapScreenState();
}

class _InjectionMapScreenState extends State<InjectionMapScreen> {
  String? _selectedMedicationId;
  PetSpecies? _previewSpeciesOverride;

  @override
  Widget build(BuildContext context) {
    final pet = widget.controller.selectedPet;
    final injectables = widget.controller.injectableMedications;
    final activeSpecies = _previewSpeciesOverride ?? pet.species;

    // 선택된 약품이 현재 펫의 주사/수액 목록에 없으면 첫 번째 항목으로 자동 보정
    Medication? selectedMed;
    if (injectables.isNotEmpty) {
      selectedMed = injectables.firstWhere(
        (m) => m.id == _selectedMedicationId,
        orElse: () => injectables.first,
      );
    }

    final report = widget.controller.reportSummary;
    final recommendedSite = selectedMed != null
        ? widget.controller.getRecommendedSiteForMedication(selectedMed.id)
        : InjectionSite.leftShoulder;
    final latestLog = selectedMed != null
        ? widget.controller.getLatestInjectionLogForMedication(selectedMed.id)
        : null;
    final recentLogs = selectedMed != null
        ? widget.controller
            .getInjectionLogsForMedication(selectedMed.id)
            .take(6)
            .toList()
        : const <DoseLog>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('주사·수액 부위 맵'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: _SpeciesToggle(
              species: activeSpecies,
              onChanged: (next) => setState(() {
                _previewSpeciesOverride = next;
              }),
            ),
          ),
        ],
      ),
      body: injectables.isEmpty
          ? _EmptyInjectableState(
              petName: pet.name,
              onAddTap: widget.onOpenAddMedication,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                // 1. 주사/수액 약품 선택 칩
                if (injectables.length > 1) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final med in injectables) ...[
                          ChoiceChip(
                            label: Text(med.name),
                            selected: med.id == selectedMed!.id,
                            onSelected: (_) =>
                                setState(() => _selectedMedicationId = med.id),
                            selectedColor: AppColors.textPrimary,
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: med.id == selectedMed.id
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                            backgroundColor: AppColors.surface,
                            side: const BorderSide(color: AppColors.border),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // 2. 자동 추천 요약 배너
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.emeraldBorder),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.emerald,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '다음 추천 부위: ${recommendedSite.labelKo}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.emeraldDark,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              latestLog != null &&
                                      latestLog.injectionSite != null
                                  ? '직전 기록: ${latestLog.injectionSite!.labelKo} (${UiDateFormatter.formatMonthDay(latestLog.administeredAt)} ${UiDateFormatter.formatTime(latestLog.administeredAt)} · ${latestLog.loggedByNickname})'
                                  : '직전 기록이 없어요. 왼쪽 어깨부터 시작해보세요.',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.emeraldDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. 인터랙티브 실루엣 맵 카드
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${selectedMed!.name} (${selectedMed.formattedDosage})',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '잔여 ${selectedMed.formattedStock}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        '실루엣 위 부위를 탭하면 즉시 투약이 기록되고 재고가 차감돼요.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      PetSilhouetteMap(
                        species: activeSpecies,
                        recommendedSite: recommendedSite,
                        lastUsedSite: latestLog?.injectionSite,
                        siteCounts: report.injectionSiteCounts,
                        height: 300,
                        onSiteTap: (site) {
                          widget.controller.recordQuickInjection(
                            medicationId: selectedMed!.id,
                            site: site,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 4. 최근 주사/수액 부위 기록 히스토리
                const Text(
                  '최근 주사·수액 부위 기록',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: recentLogs.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: Text(
                              '아직 기록된 주사 부위가 없어요.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        )
                      : Column(
                          children: [
                            for (int i = 0; i < recentLogs.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              _InjectionHistoryTile(
                                log: recentLogs[i],
                                isLatest: i == 0,
                              ),
                            ],
                          ],
                        ),
                ),
              ],
            ),
    );
  }
}

class _SpeciesToggle extends StatelessWidget {
  const _SpeciesToggle({
    required this.species,
    required this.onChanged,
  });

  final PetSpecies species;
  final ValueChanged<PetSpecies> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in PetSpecies.values)
            GestureDetector(
              onTap: () => onChanged(item),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: species == item
                      ? AppColors.surface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  item.labelKo,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight:
                        species == item ? FontWeight.w700 : FontWeight.w500,
                    color: species == item
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _InjectionHistoryTile extends StatelessWidget {
  const _InjectionHistoryTile({
    required this.log,
    required this.isLatest,
  });

  final DoseLog log;
  final bool isLatest;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isLatest ? AppColors.emerald : AppColors.border,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      log.injectionSite?.labelKo ?? '-',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (isLatest) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.emeraldSoft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '직전',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.emeraldDark,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${UiDateFormatter.formatMonthDay(log.administeredAt)} ${UiDateFormatter.formatTime(log.administeredAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Text(
            log.loggedByNickname,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyInjectableState extends StatelessWidget {
  const _EmptyInjectableState({
    required this.petName,
    required this.onAddTap,
  });

  final String petName;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.vaccines_outlined,
              size: 48,
              color: AppColors.textTertiary,
            ),
            const SizedBox(height: 12),
            Text(
              '$petName의 주사·피하수액 항목이 없어요',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              '인슐린이나 피하수액을 등록하면\n매번 반대쪽 부위를 자동으로 추천해드려요.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAddTap,
              icon: const Icon(Icons.add_rounded),
              label: const Text('주사·피하수액 등록하기'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.textPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
