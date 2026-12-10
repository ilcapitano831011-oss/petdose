import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';
import '../widgets/dose_card.dart';
import '../widgets/injection_site_picker_sheet.dart';
import '../widgets/low_stock_banner.dart';
import '../widgets/pet_selector_bar.dart';

/// [View Layer] 홈 화면: 앱 실행 즉시 오늘 해야 할 투약·수액 카드를 최상단에 노출
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenAddMedication,
  });

  final AppStateController controller;
  final VoidCallback onOpenAddMedication;

  @override
  Widget build(BuildContext context) {
    final pet = controller.selectedPet;
    final items = controller.todaySchedule;
    final lowStockAlerts = controller.lowStockAlerts;
    final (completedCount, totalScheduled) = controller.todayScheduledProgress;
    final progress =
        totalScheduled == 0 ? 1.0 : completedCount / totalScheduled;

    // 시간대별 그룹화 (표시 순서: 아침 → 점심 → 저녁 → 수시)
    final groupedBySlot = <ScheduleSlot, List<TodayDoseItem>>{};
    for (final item in items) {
      groupedBySlot
          .putIfAbsent(item.scheduleEntry.slot, () => [])
          .add(item);
    }

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. 반려동물 선택 + 가족 실시간 공유 상태 바
                    PetSelectorBar(
                      pets: controller.pets,
                      selectedPet: pet,
                      currentMember: controller.currentMember,
                      familyMembers: controller.familyMembers,
                      inviteCode: controller.family.inviteCode,
                      onSelectPet: controller.selectPet,
                      onSwitchMember: controller.switchCurrentMember,
                    ),
                    const SizedBox(height: 18),

                    // 2. 오늘 날짜 + 원탭 약품 추가 헤더
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                UiDateFormatter.formatTodayHeader(
                                  DateTime.now(),
                                ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${pet.name}의 오늘 투약',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  letterSpacing: -0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: onOpenAddMedication,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text(
                            '약품 추가',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            backgroundColor: AppColors.surface,
                            side: const BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 3. 오늘의 투약 진행률 미니 카드 (Apple Health 스타일)
                    _TodayProgressCard(
                      completedCount: completedCount,
                      totalCount: totalScheduled,
                      progress: progress,
                    ),

                    // 4. 재고 3일 치 이하 빨간색 경고 배너 (존재 시 최상단 노출)
                    if (lowStockAlerts.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      LowStockBanner(alerts: lowStockAlerts),
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // 5. 시간대별(아침/점심/저녁/수시) 투약·수액 카드 리스트
            if (items.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyMedicationState(
                  petName: pet.name,
                  onAddTap: onOpenAddMedication,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    for (final slot in ScheduleSlot.values)
                      if (groupedBySlot.containsKey(slot)) ...[
                        _SlotSectionHeader(
                          slot: slot,
                          items: groupedBySlot[slot]!,
                        ),
                        const SizedBox(height: 10),
                        for (final item in groupedBySlot[slot]!) ...[
                          DoseCard(
                            key: ValueKey('dose_card_${item.itemKey}'),
                            item: item,
                            onCompleteTap: () => _handleCompleteTap(
                              context,
                              pet: pet,
                              item: item,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 10),
                      ],
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _handleCompleteTap(
    BuildContext context, {
    required Pet pet,
    required TodayDoseItem item,
  }) {
    // 주사 또는 피하수액은 실루엣 맵 바텀시트로 부위를 탭하여 완료
    if (item.medication.type.requiresInjectionSite) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => InjectionSitePickerSheet(
          pet: pet,
          item: item,
          onConfirmSite: (site) {
            controller.completeDose(
              medicationId: item.medication.id,
              slot: item.scheduleEntry.slot,
              injectionSite: site,
            );
          },
        ),
      );
      return;
    }

    // 알약/경구약은 즉시 원탭 완료
    controller.completeDose(
      medicationId: item.medication.id,
      slot: item.scheduleEntry.slot,
    );
  }
}

class _TodayProgressCard extends StatelessWidget {
  const _TodayProgressCard({
    required this.completedCount,
    required this.totalCount,
    required this.progress,
  });

  final int completedCount;
  final int totalCount;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final isAllDone = totalCount > 0 && completedCount >= totalCount;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAllDone ? AppColors.emeraldBorder : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                isAllDone
                    ? Icons.verified_rounded
                    : Icons.schedule_rounded,
                size: 18,
                color:
                    isAllDone ? AppColors.emeraldDark : AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isAllDone
                      ? '오늘 예정된 투약을 모두 완료했어요'
                      : '오늘 정기 투약 진행 현황',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isAllDone
                        ? AppColors.emeraldDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '$completedCount / $totalCount 완료',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color:
                      isAllDone ? AppColors.emeraldDark : AppColors.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppColors.surfaceSubtle,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.emerald,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotSectionHeader extends StatelessWidget {
  const _SlotSectionHeader({
    required this.slot,
    required this.items,
  });

  final ScheduleSlot slot;
  final List<TodayDoseItem> items;

  @override
  Widget build(BuildContext context) {
    final doneCount = items.where((i) => i.isCompleted).length;
    final IconData icon;
    switch (slot) {
      case ScheduleSlot.morning:
        icon = Icons.wb_sunny_outlined;
      case ScheduleSlot.noon:
        icon = Icons.light_mode_outlined;
      case ScheduleSlot.evening:
        icon = Icons.nights_stay_outlined;
      case ScheduleSlot.prn:
        icon = Icons.medical_services_outlined;
    }

    return Row(
      children: [
        Icon(icon, size: 17, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Text(
          slot.labelKo,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          slot.defaultTimeLabel,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textTertiary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const Spacer(),
        if (slot.isScheduled)
          Text(
            '$doneCount/${items.length}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: doneCount == items.length
                  ? AppColors.emeraldDark
                  : AppColors.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
      ],
    );
  }
}

class _EmptyMedicationState extends StatelessWidget {
  const _EmptyMedicationState({
    required this.petName,
    required this.onAddTap,
  });

  final String petName;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.medication_liquid_rounded,
            size: 48,
            color: AppColors.textTertiary,
          ),
          const SizedBox(height: 12),
          Text(
            '$petName의 등록된 약품이 없어요',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '자주 먹이는 약, 인슐린, 피하수액을 등록하면\n원탭으로 투약 기록과 재고를 관리할 수 있어요.',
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
            label: const Text('첫 약품 등록하기'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.textPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
