import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/today_dose_item.dart';
import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 실제 투여량 변경(예: 피하수액 60ml 부분 투여)·투약 시각 소급 보정·1줄 메모 기록 시트
class DoseDetailCompletionSheet extends StatefulWidget {
  const DoseDetailCompletionSheet({
    super.key,
    required this.controller,
    required this.item,
  });

  final AppStateController controller;
  final TodayDoseItem item;

  @override
  State<DoseDetailCompletionSheet> createState() =>
      _DoseDetailCompletionSheetState();
}

class _DoseDetailCompletionSheetState extends State<DoseDetailCompletionSheet> {
  late final TextEditingController _dosageController;
  late final TextEditingController _memoController;
  late TimeOfDay _selectedTime;
  InjectionSite? _selectedSite;

  @override
  void initState() {
    super.initState();
    final med = widget.item.medication;
    _dosageController = TextEditingController(
      text: med.dosageAmount == med.dosageAmount.roundToDouble()
          ? med.dosageAmount.toInt().toString()
          : med.dosageAmount.toStringAsFixed(1),
    );
    _memoController = TextEditingController();
    final now = DateTime.now();
    _selectedTime = TimeOfDay(hour: now.hour, minute: now.minute);
    _selectedSite = widget.item.recommendedSite;
  }

  @override
  void dispose() {
    _dosageController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      helpText: '실제 투약한 시각 선택',
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  void _submit() {
    final actualDosage = double.tryParse(_dosageController.text.trim());
    final selectedDate = widget.controller.selectedDate;
    final administeredAt = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    widget.controller.completeDose(
      medicationId: widget.item.medication.id,
      slot: widget.item.scheduleEntry.slot,
      injectionSite: _selectedSite,
      actualDosage:
          (actualDosage != null && actualDosage > 0) ? actualDosage : null,
      administeredAt: administeredAt,
      memo: _memoController.text.trim(),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final med = widget.item.medication;
    final timeLabel =
        '${_selectedTime.hour.toString().padLeft(2, '0')}:${_selectedTime.minute.toString().padLeft(2, '0')}';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.appBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${med.name} · 상세 완료 기록',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.appTextPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '실제 투여량(예: 피하수액 절반 투여)이나 투약 시각을 정확히 기록할 수 있어요.',
                style: TextStyle(
                  fontSize: 12,
                  color: context.appTextSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('actual_dosage_field'),
                      controller: _dosageController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                      ],
                      decoration: InputDecoration(
                        labelText: '실제 투여량',
                        suffixText: med.dosageUnit,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    key: const ValueKey('actual_time_picker_button'),
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_rounded, size: 17),
                    label: Text(
                      timeLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appTextPrimary,
                      side: BorderSide(color: context.appBorder),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
              if (med.type.requiresInjectionSite) ...[
                const SizedBox(height: 14),
                Text(
                  '주사·수액 부위',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.appTextSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final site in InjectionSite.values)
                      ChoiceChip(
                        label: Text(site.labelKo),
                        selected: _selectedSite == site,
                        onSelected: (_) => setState(() => _selectedSite = site),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('dose_memo_field'),
                controller: _memoController,
                decoration: const InputDecoration(
                  labelText: '1줄 메모 (선택)',
                  hintText: '예: 식사 절반만 먹어 감량 / 몸부림쳐서 60ml 중단',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('confirm_detail_dose_button'),
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.emerald,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    '상세 기록으로 완료하기',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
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
