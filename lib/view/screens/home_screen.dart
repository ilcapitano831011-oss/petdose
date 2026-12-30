import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';
import '../widgets/dose_card.dart';
import '../widgets/dose_completion_sheet.dart';
import '../widgets/family_share_sheet.dart';
import '../widgets/injection_site_picker_sheet.dart';
import '../widgets/low_stock_banner.dart';
import '../widgets/paywall_sheet.dart';
import '../widgets/pet_form_sheet.dart';
import '../widgets/reminder_settings_sheet.dart';
import '../widgets/settings_sheet.dart';
import '../widgets/stock_refill_sheet.dart';
import '../widgets/vet_summary_card.dart';
import '../widgets/vital_card.dart';

/// [View Layer] PetDose 원페이지(One-Page) 메인 화면.
/// - 반응형 2행 헤더(360px 소형 화면·큰 글씨 완벽 대응) + 과거 날짜(< 어제 · 오늘 >) 탐색
/// - 완료된 시간대 자동 접기(아코디언) + 지연 투약 앰버 강조 + 상세 완료(부분 투여량·시각 보정)
/// - 핵심 바이탈 3종(혈당·호흡수 타이머·체중) + 30일 수의사 요약(QR·PDF·증상 메모)
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenAddMedication,
    required this.onOpenEditMedication,
  });

  final AppStateController controller;
  final VoidCallback onOpenAddMedication;
  final ValueChanged<Medication> onOpenEditMedication;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _vetSummaryKey = GlobalKey();
  final Set<ScheduleSlot> _manuallyCollapsedSlots = {};
  final Set<ScheduleSlot> _keepExpandedSlots = {};

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToVetSummary() {
    final targetContext = _vetSummaryKey.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _headerDateTitle(AppStateController controller) {
    if (controller.isViewingToday) return '오늘';
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 1));
    final selected = controller.selectedDate;
    if (selected.year == yesterday.year &&
        selected.month == yesterday.month &&
        selected.day == yesterday.day) {
      return '어제';
    }
    return UiDateFormatter.formatMonthDay(selected);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final pet = controller.selectedPet;
    final items = controller.todaySchedule;
    final lowStockAlerts = controller.lowStockAlerts;
    final currentMember = controller.currentMember;
    final memberCount = controller.familyMembers.length;
    final (completedCount, totalScheduled) = controller.todayScheduledProgress;
    final allDone = totalScheduled > 0 && completedCount == totalScheduled;

    final groupedBySlot = <ScheduleSlot, List<TodayDoseItem>>{};
    for (final item in items) {
      groupedBySlot
          .putIfAbsent(item.scheduleEntry.slot, () => [])
          .add(item);
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
          children: [
            // 1. 반응형 1행 헤더: 날짜 타이틀 + PRO 배지 | 펫 드롭다운 + 알림 + 설정
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text(
                        _headerDateTitle(controller),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: context.appTextPrimary,
                          letterSpacing: -0.8,
                          height: 1.1,
                        ),
                      ),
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
                                : context.appSurfaceSubtle,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: controller.isPro
                                  ? AppColors.emerald
                                  : context.appBorder,
                            ),
                          ),
                          child: Text(
                            controller.isPro ? 'PRO' : '무료',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: controller.isPro
                                  ? Colors.white
                                  : context.appTextSecondary,
                            ),
                          ),
                        ),
                      ),
                      if (totalScheduled > 0)
                        Container(
                          key: const ValueKey('today_progress_badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: allDone
                                ? AppColors.emeraldSoft
                                : context.appSurfaceSubtle,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: allDone
                                  ? AppColors.emeraldBorder
                                  : context.appBorder,
                            ),
                          ),
                          child: Text(
                            allDone
                                ? '오늘 완료'
                                : '$completedCount/$totalScheduled',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: allDone
                                  ? AppColors.emeraldDark
                                  : context.appTextSecondary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                _PetDropdownButton(
                  pets: controller.pets,
                  selectedPet: pet,
                  onSelectPet: controller.selectPet,
                  onAddPetTap: () => _handleAddPetTap(context),
                  onEditCurrentPetTap: () => _openPetFormSheet(
                    context,
                    existingPet: pet,
                  ),
                ),
                IconButton(
                  key: const ValueKey('reminder_settings_trigger'),
                  onPressed: () => _openReminderSheet(context),
                  icon: Icon(
                    controller.notificationsEnabled
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_off_outlined,
                    size: 20,
                    color: controller.notificationsEnabled
                        ? context.appTextPrimary
                        : AppColors.textTertiary,
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: '투약 알림 설정',
                ),
                IconButton(
                  key: const ValueKey('settings_trigger'),
                  onPressed: () => _openSettingsSheet(context),
                  icon: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: context.appTextPrimary,
                  ),
                  visualDensity: VisualDensity.compact,
                  tooltip: '화면·접근성·계정 설정',
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 2. 반응형 2행 보조 툴바: 날짜 이동(< >) + 가족 공유 + 수의사 요약 점프 + 약 추가
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // 과거 날짜 탐색 (< 어제 · 오늘 >)
                Container(
                  decoration: BoxDecoration(
                    color: context.appSurface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: context.appBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        key: const ValueKey('prev_day_button'),
                        onTap: controller.goToPreviousDay,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 6,
                          ),
                          child: Icon(
                            Icons.chevron_left_rounded,
                            size: 16,
                            color: context.appTextPrimary,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const ValueKey('date_reset_today_button'),
                        onTap: controller.goToToday,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Text(
                            UiDateFormatter.formatTodayHeader(
                              controller.selectedDate,
                            ),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: controller.isViewingToday
                                  ? context.appTextPrimary
                                  : AppColors.emeraldDark,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                      InkWell(
                        key: const ValueKey('next_day_button'),
                        onTap: controller.canGoToNextDay
                            ? controller.goToNextDay
                            : null,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 6,
                          ),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: controller.canGoToNextDay
                                ? context.appTextPrimary
                                : AppColors.textTertiary.withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 가족 공유 칩
                InkWell(
                  key: const ValueKey('family_share_trigger'),
                  onTap: () => _openFamilyShareSheet(context),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.appSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: context.appBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.emerald,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${currentMember.nickname} · $memberCount명',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: context.appTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 수의사 요약 점프 칩
                InkWell(
                  key: const ValueKey('jump_vet_summary_button'),
                  onTap: _scrollToVetSummary,
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.appSurfaceSubtle,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      '요약 ↓',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.appTextSecondary,
                      ),
                    ),
                  ),
                ),

                // + 약품 추가 버튼
                InkWell(
                  key: const ValueKey('add_med_button'),
                  onTap: () => _handleAddMedicationTap(context),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: context.isDarkMode
                          ? AppColors.emerald
                          : AppColors.textPrimary,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, size: 15, color: Colors.white),
                        SizedBox(width: 2),
                        Text(
                          '약 추가',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 샘플 체험 모드 안내 배너 (실제 데이터와 혼동 방지)
            if (controller.isDemoMode) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.emeraldBorder),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '체험 샘플(초코·나비)을 보고 있어요.',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.emeraldDark,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: controller.reopenOnboarding,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.emeraldDark,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        '내 아이로 시작',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // 3. 재고 3일 치 이하 1줄 슬림 코랄 경고 바 (원탭 리필 지원)
            if (lowStockAlerts.isNotEmpty) ...[
              const SizedBox(height: 14),
              LowStockBanner(
                alerts: lowStockAlerts,
                onRefillTap: (med) => _openStockRefillSheet(context, med),
              ),
            ],
            const SizedBox(height: 18),

            // 4. 시간대별 투약 카드 (완료된 시간대는 깔끔하게 접기 지원)
            if (items.isEmpty)
              _EmptyMedicationState(
                petName: pet.name,
                isViewingToday: controller.isViewingToday,
                onAddTap: () => _handleAddMedicationTap(context),
              )
            else
              for (final slot in ScheduleSlot.values)
                if (groupedBySlot.containsKey(slot))
                  ..._buildSlotSection(
                    context: context,
                    slot: slot,
                    slotItems: groupedBySlot[slot]!,
                  ),

            // 5. 핵심 바이탈 3종 카드 (혈당 · 심장병 호흡수 SRR 타이머 · 체중)
            if (controller.showVitalCard) ...[
              const SizedBox(height: 6),
              VitalCard(controller: controller),
              const SizedBox(height: 14),
            ] else
              const SizedBox(height: 6),

            // 6. 하단 통합 '30일 수의사 요약' 카드 (QR · 상세 · 1페이지 PDF · 주사 실루엣 · 증상 메모)
            KeyedSubtree(
              key: _vetSummaryKey,
              child: VetSummaryCard(controller: controller),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildSlotSection({
    required BuildContext context,
    required ScheduleSlot slot,
    required List<TodayDoseItem> slotItems,
  }) {
    final completedInSlot = slotItems.where((i) => i.isCompleted).length;
    final isAllCompleted =
        slot.isScheduled && slotItems.isNotEmpty && completedInSlot == slotItems.length;
    final isCollapsed = isAllCompleted &&
        (_manuallyCollapsedSlots.contains(slot) ||
            (!_keepExpandedSlots.contains(slot) &&
                !widget.controller.isViewingToday));

    return [
      InkWell(
        key: ValueKey('slot_header_${slot.value}'),
        onTap: isAllCompleted
            ? () {
                setState(() {
                  if (isCollapsed) {
                    _manuallyCollapsedSlots.remove(slot);
                    _keepExpandedSlots.add(slot);
                  } else {
                    _manuallyCollapsedSlots.add(slot);
                    _keepExpandedSlots.remove(slot);
                  }
                });
              }
            : null,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 2),
          child: Row(
            children: [
              Text(
                slot.isScheduled
                    ? '${slot.defaultTimeLabel} · ${slot.labelKo}'
                    : '수시 · 필요 시',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isAllCompleted
                      ? AppColors.emeraldDark
                      : context.appTextSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (isAllCompleted) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.emeraldSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$completedInSlot/${slotItems.length} 완료',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.emeraldDark,
                    ),
                  ),
                ),
                const Spacer(),
                Icon(
                  isCollapsed
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_up_rounded,
                  size: 18,
                  color: context.appTextSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
      if (!isCollapsed) ...[
        for (final item in slotItems) ...[
          DoseCard(
            key: ValueKey('dose_card_${item.itemKey}'),
            item: item,
            onCompleteTap: () => _handleCompleteTap(context, item),
            onDetailCompleteTap: () => _openDetailCompletionSheet(context, item),
            onManageTap: () => _openStockRefillSheet(context, item.medication),
            onUndoTap: item.completedLog != null
                ? () => _confirmUndoDose(context, item)
                : null,
          ),
          const SizedBox(height: 10),
        ],
      ] else
        const SizedBox(height: 6),
      const SizedBox(height: 8),
    ];
  }

  void _handleAddMedicationTap(BuildContext context) {
    final decision = widget.controller.addMedicationDecision;
    if (!decision.isAllowed) {
      _openPaywallSheet(context, featureLabel: decision.requiredFeatureLabel);
      return;
    }
    widget.onOpenAddMedication();
  }

  void _handleAddPetTap(BuildContext context) {
    final decision = widget.controller.addPetDecision;
    if (!decision.isAllowed) {
      _openPaywallSheet(context, featureLabel: decision.requiredFeatureLabel);
      return;
    }
    _openPetFormSheet(context);
  }

  void _openSettingsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SettingsSheet(controller: widget.controller),
    );
  }

  void _openPetFormSheet(BuildContext context, {Pet? existingPet}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PetFormSheet(
        controller: widget.controller,
        existingPet: existingPet,
      ),
    );
  }

  void _openStockRefillSheet(BuildContext context, Medication medication) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => StockRefillSheet(
        controller: widget.controller,
        medication: medication,
        onEditMedication: () => widget.onOpenEditMedication(medication),
      ),
    );
  }

  void _openDetailCompletionSheet(BuildContext context, TodayDoseItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => DoseDetailCompletionSheet(
        controller: widget.controller,
        item: item,
      ),
    );
  }

  Future<void> _confirmUndoDose(
    BuildContext context,
    TodayDoseItem item,
  ) async {
    final log = item.completedLog;
    if (log == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('투약 완료를 취소할까요?'),
        content: Text(
          '${item.medication.name} (${UiDateFormatter.formatTime(log.administeredAt)} · ${log.loggedByNickname}) 기록이 취소되고 차감된 재고가 복원돼요.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('유지'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.textPrimary,
              foregroundColor: Colors.white,
            ),
            child: const Text('기록 취소'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      widget.controller.undoDose(log.id);
    }
  }

  void _openPaywallSheet(BuildContext context, {String? featureLabel}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => PaywallSheet(
        controller: widget.controller,
        featureLabel: featureLabel,
      ),
    );
  }

  void _openReminderSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ReminderSettingsSheet(controller: widget.controller),
    );
  }

  void _openFamilyShareSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FamilyShareSheet(controller: widget.controller),
    );
  }

  void _handleCompleteTap(BuildContext context, TodayDoseItem item) {
    _keepExpandedSlots.add(item.scheduleEntry.slot);
    _manuallyCollapsedSlots.remove(item.scheduleEntry.slot);
    if (item.medication.type.requiresInjectionSite) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.appSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => InjectionSitePickerSheet(
          controller: widget.controller,
          item: item,
          onConfirmSite: (site) {
            widget.controller.completeDose(
              medicationId: item.medication.id,
              slot: item.scheduleEntry.slot,
              injectionSite: site,
            );
          },
        ),
      );
      return;
    }

    widget.controller.completeDose(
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
    required this.onAddPetTap,
    required this.onEditCurrentPetTap,
  });

  final List<Pet> pets;
  final Pet selectedPet;
  final ValueChanged<String> onSelectPet;
  final VoidCallback onAddPetTap;
  final VoidCallback onEditCurrentPetTap;

  static const String _actionAddPet = '__add_pet__';
  static const String _actionEditPet = '__edit_pet__';

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      key: const ValueKey('pet_dropdown_trigger'),
      onSelected: (value) {
        if (value == _actionAddPet) {
          onAddPetTap();
        } else if (value == _actionEditPet) {
          onEditCurrentPetTap();
        } else {
          onSelectPet(value);
        }
      },
      color: context.appSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: context.appBorder),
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
                      : context.appTextSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  '${pet.name} (${pet.weightKg.toStringAsFixed(1)}kg)',
                  style: TextStyle(
                    fontWeight: pet.id == selectedPet.id
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: context.appTextPrimary,
                  ),
                ),
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          key: const ValueKey('menu_edit_pet'),
          value: _actionEditPet,
          child: Row(
            children: [
              Icon(
                Icons.edit_outlined,
                size: 16,
                color: context.appTextSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                '현재 프로필 수정',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.appTextPrimary,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          key: ValueKey('menu_add_pet'),
          value: _actionAddPet,
          child: Row(
            children: [
              Icon(
                Icons.add_circle_outline_rounded,
                size: 16,
                color: AppColors.emeraldDark,
              ),
              SizedBox(width: 8),
              Text(
                '반려동물 추가',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.emeraldDark,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: context.appSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.appBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selectedPet.species == PetSpecies.dog
                  ? Icons.pets_rounded
                  : Icons.cruelty_free_rounded,
              size: 15,
              color: context.appTextPrimary,
            ),
            const SizedBox(width: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 72),
              child: Text(
                selectedPet.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.appTextPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: context.appTextSecondary,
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
    required this.isViewingToday,
    required this.onAddTap,
  });

  final String petName;
  final bool isViewingToday;
  final VoidCallback onAddTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.appBorder),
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
            isViewingToday
                ? '$petName의 오늘 예정된 약품이 없어요'
                : '$petName의 선택한 날짜에 예정된 약품이 없어요',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: context.appTextPrimary,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onAddTap,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('약품 등록하기'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.emerald,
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
