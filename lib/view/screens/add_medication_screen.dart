import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/core.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 약품·인슐린·피하수액 등록 및 수정 화면
class AddMedicationScreen extends StatefulWidget {
  const AddMedicationScreen({
    super.key,
    required this.controller,
    this.existingMedication,
  });

  final AppStateController controller;
  final Medication? existingMedication;

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _dosageController;
  late final TextEditingController _unitController;
  late final TextEditingController _stockController;

  late MedicationType _selectedType;
  late final Set<ScheduleSlot> _selectedSlots;
  late final Map<ScheduleSlot, String> _slotTimeLabels;
  late RecurrenceType _recurrenceType;
  late int _intervalDays;
  late Set<int> _selectedWeekdays;

  bool get _isEditing => widget.existingMedication != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMedication;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _dosageController = TextEditingController(
      text: existing != null ? _fmtNum(existing.dosageAmount) : '1',
    );
    _unitController = TextEditingController(
      text: existing?.dosageUnit ?? '정',
    );
    _stockController = TextEditingController(
      text: existing != null ? _fmtNum(existing.stockRemaining) : '30',
    );
    _selectedType = existing?.type ?? MedicationType.pill;
    _recurrenceType = existing?.recurrenceType ?? RecurrenceType.daily;
    _intervalDays = existing?.intervalDays ?? 2;
    _selectedWeekdays =
        (existing?.weekdays ?? const [1, 3, 5]).toSet();

    _slotTimeLabels = {
      for (final slot in ScheduleSlot.values) slot: slot.defaultTimeLabel,
    };

    if (existing != null && existing.scheduleTimes.isNotEmpty) {
      _selectedSlots = existing.scheduleTimes.map((e) => e.slot).toSet();
      for (final entry in existing.scheduleTimes) {
        _slotTimeLabels[entry.slot] = entry.timeLabel;
      }
    } else {
      _selectedSlots = {
        ScheduleSlot.morning,
        ScheduleSlot.evening,
      };
    }

    _dosageController.addListener(_refreshPreview);
    _unitController.addListener(_refreshPreview);
    _stockController.addListener(_refreshPreview);
  }

  String _fmtNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  void _refreshPreview() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _dosageController.removeListener(_refreshPreview);
    _unitController.removeListener(_refreshPreview);
    _stockController.removeListener(_refreshPreview);
    _nameController.dispose();
    _dosageController.dispose();
    _unitController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  void _onTypeChanged(MedicationType type) {
    setState(() {
      _selectedType = type;
      if (!_isEditing) {
        _unitController.text = type.defaultUnit;
        switch (type) {
          case MedicationType.pill:
            _dosageController.text = '1';
            _stockController.text = '30';
          case MedicationType.injection:
            _dosageController.text = '2.5';
            _stockController.text = '40';
          case MedicationType.fluid:
            _dosageController.text = '100';
            _stockController.text = '1000';
        }
      }
    });
  }

  void _toggleSlot(ScheduleSlot slot) {
    setState(() {
      if (slot == ScheduleSlot.prn) {
        if (_selectedSlots.contains(ScheduleSlot.prn)) {
          _selectedSlots.remove(ScheduleSlot.prn);
        } else {
          _selectedSlots
            ..clear()
            ..add(ScheduleSlot.prn);
        }
        return;
      }

      _selectedSlots.remove(ScheduleSlot.prn);
      if (_selectedSlots.contains(slot)) {
        _selectedSlots.remove(slot);
      } else {
        _selectedSlots.add(slot);
      }
    });
  }

  Future<void> _pickSlotTime(ScheduleSlot slot) async {
    final currentLabel = _slotTimeLabels[slot] ?? slot.defaultTimeLabel;
    final (hour, minute) = ReminderService.parseTimeLabel(currentLabel, slot);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
      helpText: '${slot.labelKo} 투약 알림 시각 선택',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _slotTimeLabels[slot] =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _confirmDelete() async {
    final existing = widget.existingMedication;
    if (existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${existing.name}을(를) 삭제할까요?'),
        content: const Text('이 약품의 투약 기록도 함께 삭제되며 되돌릴 수 없어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coralDark,
              foregroundColor: Colors.white,
            ),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      widget.controller.deleteMedication(existing.id);
      Navigator.of(context).pop();
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSlots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('투약 시간대를 최소 1개 이상 선택해주세요.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final dosage = double.parse(_dosageController.text.trim());
    final stock = double.parse(_stockController.text.trim());
    final orderedSlots = ScheduleSlot.values
        .where(_selectedSlots.contains)
        .map(
          (slot) => ScheduleEntry(
            slot: slot,
            timeLabel: _slotTimeLabels[slot] ?? slot.defaultTimeLabel,
          ),
        )
        .toList();

    if (_isEditing) {
      widget.controller.updateMedication(
        medicationId: widget.existingMedication!.id,
        name: _nameController.text.trim(),
        type: _selectedType,
        dosageAmount: dosage,
        dosageUnit: _unitController.text.trim(),
        stockRemaining: stock,
        scheduleTimes: orderedSlots,
        recurrenceType: _recurrenceType,
        intervalDays: _recurrenceType == RecurrenceType.everyNDays
            ? _intervalDays
            : 1,
        weekdays: _recurrenceType == RecurrenceType.specificWeekdays
            ? (_selectedWeekdays.toList()..sort())
            : const [1, 2, 3, 4, 5, 6, 7],
      );
    } else {
      widget.controller.registerMedication(
        name: _nameController.text.trim(),
        type: _selectedType,
        dosageAmount: dosage,
        dosageUnit: _unitController.text.trim(),
        stockRemaining: stock,
        scheduleTimes: orderedSlots,
        recurrenceType: _recurrenceType,
        intervalDays: _recurrenceType == RecurrenceType.everyNDays
            ? _intervalDays
            : 1,
        weekdays: _recurrenceType == RecurrenceType.specificWeekdays
            ? (_selectedWeekdays.toList()..sort())
            : const [1, 2, 3, 4, 5, 6, 7],
      );
    }

    Navigator.of(context).pop();
  }

  Future<void> _openOcrImportSheet() async {
    final textController = TextEditingController();
    const parser = PrescriptionOcrParser();
    final parsed = await showModalBottomSheet<ParsedPrescriptionMedication>(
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
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '약봉투 · 처방전 자동 입력',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ctx.appTextPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '약봉투 문구(스캔 텍스트 또는 병원 안내)를 붙여넣으면 약품명·용량·횟수·보유량을 자동 채워드려요.',
                  style: TextStyle(fontSize: 12, color: ctx.appTextSecondary),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ActionChip(
                      label: const Text('예시: 심장약 14일분'),
                      onPressed: () => textController.text =
                          '베트메딘 1.25mg 1회 0.5정 1일 2회 14일분',
                    ),
                    ActionChip(
                      label: const Text('예시: 격일 피하수액'),
                      onPressed: () => textController.text =
                          '하트만 피하수액 100ml 격일 10회분',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('ocr_input_field'),
                  controller: textController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: '예: 베트메딘 1회 0.5정 1일 2회 14일분',
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('ocr_apply_button'),
                    onPressed: () {
                      final result = parser.parse(textController.text);
                      Navigator.of(ctx).pop(result);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '처방 내용 자동 채우기',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    textController.dispose();

    if (parsed != null && mounted) {
      setState(() {
        _selectedType = parsed.type;
        _nameController.text = parsed.name;
        _dosageController.text = _fmtNum(parsed.dosageAmount);
        _unitController.text = parsed.dosageUnit;
        _stockController.text = _fmtNum(parsed.stockRemaining);
        _selectedSlots
          ..clear()
          ..addAll(parsed.slots);
        _recurrenceType = parsed.recurrenceType;
        _intervalDays = parsed.intervalDays > 1 ? parsed.intervalDays : 2;
      });
    }
  }

  String? _buildStockPreviewText() {
    final dosage = double.tryParse(_dosageController.text.trim());
    final stock = double.tryParse(_stockController.text.trim());
    if (dosage == null || dosage <= 0 || stock == null || stock < 0) {
      return null;
    }
    final doses = (stock / dosage).floor();
    final dailySlots = _selectedSlots.where((s) => s.isScheduled).length;
    if (dailySlots == 0) {
      return '현재 보유량 기준 약 $doses회 투여 가능';
    }
    final days = stock / (dailySlots * dosage);
    final daysStr = days == days.roundToDouble()
        ? '${days.toInt()}일'
        : '${days.toStringAsFixed(1)}일';
    return '하루 $dailySlots회 기준 약 $daysStr 치 ($doses회)';
  }

  bool _isPreviewLowStock() {
    final dosage = double.tryParse(_dosageController.text.trim());
    final stock = double.tryParse(_stockController.text.trim());
    if (dosage == null || dosage <= 0 || stock == null || stock < 0) {
      return false;
    }
    final dailySlots = _selectedSlots.where((s) => s.isScheduled).length;
    if (dailySlots == 0) {
      return (stock / dosage).floor() <= 2;
    }
    return (stock / (dailySlots * dosage)) <= InventoryService.lowStockDaysThreshold;
  }

  @override
  Widget build(BuildContext context) {
    final pet = widget.controller.selectedPet;
    final previewText = _buildStockPreviewText();
    final previewLow = _isPreviewLowStock();
    final selectedScheduledSlots = ScheduleSlot.values
        .where((s) => s.isScheduled && _selectedSlots.contains(s))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? '${pet.name} 약품 수정' : '${pet.name} 약품 등록'),
        actions: [
          if (_isEditing)
            TextButton.icon(
              key: const ValueKey('delete_med_button'),
              onPressed: _confirmDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: AppColors.coralDark,
              ),
              label: const Text(
                '삭제',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.coralDark,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              // 0. 약봉투/처방전 OCR 자동 입력 도우미
              if (!_isEditing) ...[
                OutlinedButton.icon(
                  key: const ValueKey('open_ocr_import_button'),
                  onPressed: _openOcrImportSheet,
                  icon: const Icon(Icons.document_scanner_outlined, size: 18),
                  label: const Text(
                    '약봉투 · 처방전 문구로 자동 입력하기',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.emeraldDark,
                    side: const BorderSide(color: AppColors.emeraldBorder),
                    backgroundColor: AppColors.emeraldSoft,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // 1. 약품 유형 선택
              const _FieldLabel(title: '약품 유형'),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final type in MedicationType.values) ...[
                    Expanded(
                      child: _TypeCard(
                        type: type,
                        isSelected: _selectedType == type,
                        onTap: () => _onTypeChanged(type),
                      ),
                    ),
                    if (type != MedicationType.values.last)
                      const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 20),

              // 2. 약품명
              const _FieldLabel(title: '약품·수액 이름'),
              const SizedBox(height: 8),
              TextFormField(
                key: const ValueKey('med_name_field'),
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: _selectedType == MedicationType.fluid
                      ? '예: 하트만 피하수액'
                      : _selectedType == MedicationType.injection
                          ? '예: 캐닌슐린 (인슐린)'
                          : '예: 베트메딘 (심장약)',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '약품 이름을 입력해주세요.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // 3. 1회 투여량 & 단위
              const _FieldLabel(title: '1회 투여량 및 단위'),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      key: const ValueKey('med_dosage_field'),
                      controller: _dosageController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                      ],
                      decoration: const InputDecoration(
                        labelText: '1회 투여량',
                        hintText: '예: 1, 2.5, 100',
                      ),
                      validator: (value) {
                        final parsed = double.tryParse(value?.trim() ?? '');
                        if (parsed == null || parsed <= 0) {
                          return '0보다 큰 숫자';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      key: const ValueKey('med_unit_field'),
                      controller: _unitController,
                      decoration: const InputDecoration(
                        labelText: '단위',
                        hintText: '정 / IU / ml',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return '단위 입력';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 4. 총 보유 재고량
              const _FieldLabel(
                title: '현재 총 보유량 (재고 카운트다운)',
                subtitle: '남은 재고가 3일 치 이하가 되면 홈 상단에 빨간 경고 배지가 떠요.',
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const ValueKey('med_stock_field'),
                controller: _stockController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                decoration: InputDecoration(
                  labelText: '총 보유량',
                  suffixText: _unitController.text.trim().isEmpty
                      ? _selectedType.defaultUnit
                      : _unitController.text.trim(),
                ),
                validator: (value) {
                  final parsed = double.tryParse(value?.trim() ?? '');
                  if (parsed == null || parsed < 0) {
                    return '0 이상의 숫자를 입력해주세요.';
                  }
                  return null;
                },
              ),
              if (previewText != null) ...[
                const SizedBox(height: 6),
                Text(
                  previewText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: previewLow
                        ? AppColors.coralDark
                        : AppColors.emeraldDark,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // 5. 투약 시간대 선택 + 커스텀 알림 시각
              const _FieldLabel(
                title: '투약 시간대 및 알림 시각',
                subtitle: '시간대를 선택한 뒤 아래 시각 배지를 탭해 원하는 시각으로 바꿀 수 있어요.',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final slot in ScheduleSlot.values)
                    FilterChip(
                      label: Text(
                        slot.isScheduled
                            ? '${slot.labelKo} (${_slotTimeLabels[slot] ?? slot.defaultTimeLabel})'
                            : '${slot.labelKo} (${slot.defaultTimeLabel})',
                      ),
                      selected: _selectedSlots.contains(slot),
                      onSelected: (_) => _toggleSlot(slot),
                      selectedColor: AppColors.emeraldSoft,
                      checkmarkColor: AppColors.emeraldDark,
                      side: BorderSide(
                        color: _selectedSlots.contains(slot)
                            ? AppColors.emerald
                            : AppColors.border,
                      ),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _selectedSlots.contains(slot)
                            ? AppColors.emeraldDark
                            : AppColors.textPrimary,
                      ),
                    ),
                ],
              ),
              if (selectedScheduledSlots.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final slot in selectedScheduledSlots)
                      ActionChip(
                        key: ValueKey('pick_time_${slot.value}'),
                        onPressed: () => _pickSlotTime(slot),
                        avatar: const Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.border),
                        label: Text(
                          '${slot.labelKo} ${_slotTimeLabels[slot] ?? slot.defaultTimeLabel} 변경',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              // 6. 반복 주기 (매일 / 격일·N일 간격 / 특정 요일)
              if (!_selectedSlots.contains(ScheduleSlot.prn)) ...[
                const SizedBox(height: 20),
                const _FieldLabel(
                  title: '투약 반복 주기',
                  subtitle: '격일 피하수액이나 월·수·금 처방 약품에 맞춰 이행률과 재고를 정확히 계산해요.',
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final rec in RecurrenceType.values)
                      ChoiceChip(
                        key: ValueKey('recurrence_${rec.value}'),
                        label: Text(rec.labelKo),
                        selected: _recurrenceType == rec,
                        onSelected: (_) => setState(() => _recurrenceType = rec),
                      ),
                  ],
                ),
                if (_recurrenceType == RecurrenceType.everyNDays) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final days in const [2, 3, 4, 7])
                        ChoiceChip(
                          label: Text(days == 2 ? '격일 (2일마다)' : '$days일마다'),
                          selected: _intervalDays == days,
                          onSelected: (_) =>
                              setState(() => _intervalDays = days),
                        ),
                    ],
                  ),
                ],
                if (_recurrenceType == RecurrenceType.specificWeekdays) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (int day = 1; day <= 7; day++)
                        FilterChip(
                          label: Text(
                            const ['', '월', '화', '수', '목', '금', '토', '일'][day],
                          ),
                          selected: _selectedWeekdays.contains(day),
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedWeekdays.add(day);
                              } else if (_selectedWeekdays.length > 1) {
                                _selectedWeekdays.remove(day);
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 28),

              // 저장 버튼
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('save_med_button'),
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.textPrimary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text(
                    _isEditing ? '변경사항 저장' : '약품 등록 완료',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.title,
    this.subtitle,
  });

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.type,
    required this.isSelected,
    required this.onTap,
  });

  final MedicationType type;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final String shortLabel;
    switch (type) {
      case MedicationType.pill:
        icon = Icons.medication_rounded;
        shortLabel = '알약/경구';
      case MedicationType.injection:
        icon = Icons.vaccines_rounded;
        shortLabel = '주사';
      case MedicationType.fluid:
        icon = Icons.water_drop_rounded;
        shortLabel = '피하수액';
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.textPrimary : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppColors.textPrimary : AppColors.border,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 22,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(height: 6),
            Text(
              shortLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
