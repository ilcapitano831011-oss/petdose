import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 재고 부족 배너 또는 약품 카드에서 원탭으로 재고를 보충하거나 수정으로 이동하는 바텀시트
class StockRefillSheet extends StatefulWidget {
  const StockRefillSheet({
    super.key,
    required this.controller,
    required this.medication,
    this.onEditMedication,
  });

  final AppStateController controller;
  final Medication medication;
  final VoidCallback? onEditMedication;

  @override
  State<StockRefillSheet> createState() => _StockRefillSheetState();
}

class _StockRefillSheetState extends State<StockRefillSheet> {
  final _customAmountController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _customAmountController.dispose();
    super.dispose();
  }

  List<({String label, double amount})> _quickPresets(Medication med) {
    final dailyDoses = med.scheduledDosesPerDay;
    if (dailyDoses > 0) {
      final dailyUsage = dailyDoses * med.dosageAmount;
      return [
        (label: '+7일 치 (${_fmt(dailyUsage * 7)} ${med.dosageUnit})', amount: dailyUsage * 7),
        (label: '+14일 치 (${_fmt(dailyUsage * 14)} ${med.dosageUnit})', amount: dailyUsage * 14),
        (label: '+30일 치 (${_fmt(dailyUsage * 30)} ${med.dosageUnit})', amount: dailyUsage * 30),
      ];
    }
    return [
      (label: '+5회 (${_fmt(med.dosageAmount * 5)} ${med.dosageUnit})', amount: med.dosageAmount * 5),
      (label: '+10회 (${_fmt(med.dosageAmount * 10)} ${med.dosageUnit})', amount: med.dosageAmount * 10),
      (label: '+20회 (${_fmt(med.dosageAmount * 20)} ${med.dosageUnit})', amount: med.dosageAmount * 20),
    ];
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  void _applyRefill(double amount) {
    widget.controller.refillMedicationStock(
      medicationId: widget.medication.id,
      addedAmount: amount,
    );
    Navigator.of(context).pop();
  }

  void _submitCustom() {
    final parsed = double.tryParse(_customAmountController.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _errorText = '0보다 큰 보충 수량을 입력해주세요.');
      return;
    }
    _applyRefill(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final med = widget.medication;
    final presets = _quickPresets(med);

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
                          med.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '1회 ${med.formattedDosage} · 현재 잔여 ${med.formattedStock}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onEditMedication != null)
                    OutlinedButton.icon(
                      key: const ValueKey('edit_med_from_sheet_button'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onEditMedication!();
                      },
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: const Text(
                        '약품 수정',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                '원탭 빠른 재고 보충',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (int i = 0; i < presets.length; i++)
                    ActionChip(
                      key: ValueKey('refill_preset_$i'),
                      onPressed: () => _applyRefill(presets[i].amount),
                      backgroundColor: AppColors.emeraldSoft,
                      side: const BorderSide(color: AppColors.emeraldBorder),
                      label: Text(
                        presets[i].label,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.emeraldDark,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                '직접 수량 추가',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('custom_refill_field'),
                      controller: _customAmountController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                      ],
                      decoration: InputDecoration(
                        hintText: '추가할 수량 입력',
                        suffixText: med.dosageUnit,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const ValueKey('apply_custom_refill_button'),
                    onPressed: _submitCustom,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.textPrimary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      '보충',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 6),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.coralDark,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
