import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 약품·인슐린·피하수액 등록 화면
class AddMedicationScreen extends StatefulWidget {
  const AddMedicationScreen({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController(text: '1');
  final _unitController = TextEditingController(text: '정');
  final _stockController = TextEditingController(text: '30');

  MedicationType _selectedType = MedicationType.pill;
  final Set<ScheduleSlot> _selectedSlots = {
    ScheduleSlot.morning,
    ScheduleSlot.evening,
  };

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _unitController.dispose();
    _stockController.dispose();
    super.dispose();
  }

  void _onTypeChanged(MedicationType type) {
    setState(() {
      _selectedType = type;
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
            timeLabel: slot.defaultTimeLabel,
          ),
        )
        .toList();

    widget.controller.registerMedication(
      name: _nameController.text.trim(),
      type: _selectedType,
      dosageAmount: dosage,
      dosageUnit: _unitController.text.trim(),
      stockRemaining: stock,
      scheduleTimes: orderedSlots,
    );

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final pet = widget.controller.selectedPet;

    return Scaffold(
      appBar: AppBar(
        title: Text('${pet.name} 약품 등록'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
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
              const SizedBox(height: 20),

              // 5. 투약 시간대 선택
              const _FieldLabel(
                title: '투약 시간대',
                subtitle: '정기 투약 시간대(아침/점심/저녁)를 중복 선택하거나 수시로 설정하세요.',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final slot in ScheduleSlot.values)
                    FilterChip(
                      label: Text('${slot.labelKo} (${slot.defaultTimeLabel})'),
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
              const SizedBox(height: 28),

              // 저장 버튼
              SizedBox(
                width: double.infinity,
                child: FilledButton(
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
                  child: const Text(
                    '약품 등록 완료',
                    style: TextStyle(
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
