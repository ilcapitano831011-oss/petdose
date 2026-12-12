import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';
import '../widgets/dose_card.dart';
import '../widgets/family_share_sheet.dart';
import '../widgets/injection_site_picker_sheet.dart';
import '../widgets/low_stock_banner.dart';
import '../widgets/paywall_sheet.dart';
import '../widgets/reminder_settings_sheet.dart';
import '../widgets/vet_summary_card.dart';

/// [View Layer] PetDose 원페이지(One-Page) 메인 화면.
/// 상단(오늘 투약 원탭 + 재고 1줄 경고) + 하단(30일 수의사 요약 + 주사 실루엣 + 원탭 증상 태그 + 실제 PDF)
/// + Phase 3 로컬 알림 설정 + Phase 4 Pro 페이월 게이팅을 한 화면에 깔끔하게 담는다.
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
    final currentMember = controller.currentMember;
    final memberCount = controller.familyMembers.length;

    final groupedBySlot = <ScheduleSlot, List<TodayDoseItem>>{};
    for (final item in items) {
      groupedBySlot
          .putIfAbsent(item.scheduleEntry.slot, () => [])
          .add(item);
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
          children: [
            // 1. 초간결 상단 헤더
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            '오늘',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.9,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            key: const ValueKey('pro_badge_trigger'),
                            onTap: () => _openPaywallSheet(context),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: controller.isPro
                                    ? AppColors.emerald
                                    : AppColors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: controller.isPro
                                      ? AppColors.emerald
                                      : AppColors.border,
                                ),
                              ),
                              child: Text(
                                controller.isPro ? 'PRO' : '무료',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: controller.isPro
                                      ? Colors.white
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      InkWell(
                        key: const ValueKey('family_share_trigger'),
                        onTap: () => _openFamilyShareSheet(context),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.emerald,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${currentMember.nickname} · 가족 $memberCount명 공유',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: AppColors.textTertiary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  key: const ValueKey('reminder_settings_trigger'),
                  onPressed: () => _openReminderSheet(context),
                  icon: Icon(
                    controller.notificationsEnabled
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_off_outlined,
                    size: 20,
                    color: controller.notificationsEnabled
                        ? AppColors.textPrimary
                        : AppColors.textTertiary,
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: '투약 알림 설정',
                ),
                const SizedBox(width: 4),
                _PetDropdownButton(
                  pets: controller.pets,
                  selectedPet: pet,
                  onSelectPet: controller.selectPet,
                ),
                const SizedBox(width: 6),
                InkWell(
                  key: const ValueKey('add_med_button'),
                  onTap: () => _handleAddMedicationTap(context),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_rounded,
                          size: 16,
                          color: AppColors.textPrimary,
                        ),
                        SizedBox(width: 2),
                        Text(
                          '추가',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 2. 재고 3일 치 이하 1줄 슬림 코랄 경고 바
            if (lowStockAlerts.isNotEmpty) ...[
              const SizedBox(height: 16),
              LowStockBanner(alerts: lowStockAlerts),
            ],
            const SizedBox(height: 20),

            // 3. 시간대별 오늘의 원탭 투약 카드
            if (items.isEmpty)
              _EmptyMedicationState(
                petName: pet.name,
                onAddTap: () => _handleAddMedicationTap(context),
              )
            else
              for (final slot in ScheduleSlot.values)
                if (groupedBySlot.containsKey(slot)) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      slot.isScheduled
                          ? '${slot.defaultTimeLabel} · ${slot.labelKo}'
                          : '수시 · 필요 시',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  for (final item in groupedBySlot[slot]!) ...[
                    DoseCard(
                      key: ValueKey('dose_card_${item.itemKey}'),
                      item: item,
                      onCompleteTap: () => _handleCompleteTap(context, item),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 10),
                ],

            // 4. 하단 통합 '30일 수의사 요약' 카드
            const SizedBox(height: 6),
            VetSummaryCard(controller: controller),
          ],
        ),
      ),
    );
  }

  void _handleAddMedicationTap(BuildContext context) {
    final decision = controller.addMedicationDecision;
    if (!decision.isAllowed) {
      _openPaywallSheet(context, featureLabel: decision.requiredFeatureLabel);
      return;
    }
    onOpenAddMedication();
  }

  void _openPaywallSheet(BuildContext context, {String? featureLabel}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PaywallSheet(
        controller: controller,
        featureLabel: featureLabel,
      ),
    );
  }

  void _openReminderSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ReminderSettingsSheet(controller: controller),
    );
  }

  void _openFamilyShareSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FamilyShareSheet(controller: controller),
    );
  }

  void _handleCompleteTap(BuildContext context, TodayDoseItem item) {
    if (item.medication.type.requiresInjectionSite) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => InjectionSitePickerSheet(
          controller: controller,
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

    controller.completeDose(
      medicationId: item.medication.id,
      slot: item.scheduleEntry.slot,
    );
  }
}

class _PetDropdownButton extends StatelessWidget {
  const _PetDropdownButton({
    required this.pets,
    required this.selectedPet,
    required this.onSelectPet,
  });

  final List<Pet> pets;
  final Pet selectedPet;
  final ValueChanged<String> onSelectPet;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      onSelected: onSelectPet,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      itemBuilder: (context) => [
        for (final pet in pets)
          PopupMenuItem<String>(
            value: pet.id,
            child: Row(
              children: [
                Icon(
                  pet.species == PetSpecies.dog
                      ? Icons.pets_rounded
                      : Icons.cruelty_free_rounded,
                  size: 16,
                  color: pet.id == selectedPet.id
                      ? AppColors.emeraldDark
                      : AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  '${pet.name} (${pet.weightKg.toStringAsFixed(1)}kg)',
                  style: TextStyle(
                    fontWeight: pet.id == selectedPet.id
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selectedPet.species == PetSpecies.dog
                  ? Icons.pets_rounded
                  : Icons.cruelty_free_rounded,
              size: 15,
              color: AppColors.textPrimary,
            ),
            const SizedBox(width: 4),
            Text(
              selectedPet.name,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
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
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.medication_liquid_rounded,
            size: 38,
            color: AppColors.textTertiary,
          ),
          const SizedBox(height: 10),
          Text(
            '$petName의 등록된 약품이 없어요',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onAddTap,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('첫 약품 등록하기'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.textPrimary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
