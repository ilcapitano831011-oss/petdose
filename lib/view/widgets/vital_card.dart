import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 핵심 바이탈 3종(당뇨 혈당 · 심장병 안정 시 호흡수 SRR · 체중) 컴팩트 카드
class VitalCard extends StatelessWidget {
  const VitalCard({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  Widget build(BuildContext context) {
    final glucose = controller.getLatestVital(VitalType.bloodGlucose);
    final srr = controller.getLatestVital(VitalType.respiratoryRate);
    final weight = controller.getLatestVital(VitalType.weight);

    return Container(
      key: const ValueKey('vital_summary_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '핵심 바이탈 (혈당 · 호흡수 · 체중)',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: context.appTextPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                key: const ValueKey('srr_timer_trigger'),
                onPressed: () => _openSrrTimerSheet(context),
                icon: const Icon(Icons.timer_outlined, size: 15),
                label: const Text(
                  '호흡수 측정',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.emeraldDark,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _VitalTile(
                  key: const ValueKey('vital_tile_glucose'),
                  type: VitalType.bloodGlucose,
                  record: glucose,
                  onTap: () => _openVitalInputSheet(
                    context,
                    VitalType.bloodGlucose,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VitalTile(
                  key: const ValueKey('vital_tile_srr'),
                  type: VitalType.respiratoryRate,
                  record: srr,
                  onTap: () => _openSrrTimerSheet(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VitalTile(
                  key: const ValueKey('vital_tile_weight'),
                  type: VitalType.weight,
                  record: weight,
                  fallbackText:
                      '${controller.selectedPet.weightKg.toStringAsFixed(1)} kg',
                  onTap: () => _openVitalInputSheet(context, VitalType.weight),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openVitalInputSheet(BuildContext context, VitalType type) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _VitalInputSheet(
        controller: controller,
        type: type,
      ),
    );
  }

  void _openSrrTimerSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SrrCounterSheet(controller: controller),
    );
  }
}

class _VitalTile extends StatelessWidget {
  const _VitalTile({
    super.key,
    required this.type,
    required this.record,
    required this.onTap,
    this.fallbackText,
  });

  final VitalType type;
  final VitalRecord? record;
  final VoidCallback onTap;
  final String? fallbackText;

  @override
  Widget build(BuildContext context) {
    final isWarn = record?.isWarningRange ?? false;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: isWarn ? AppColors.coralSoft : context.appBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isWarn ? AppColors.coralBorder : context.appBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              type.labelKo,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isWarn ? AppColors.coralDark : context.appTextSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              record?.formattedValue ?? fallbackText ?? '+ 기록',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: isWarn
                    ? AppColors.coralDark
                    : record != null || fallbackText != null
                        ? context.appTextPrimary
                        : AppColors.emeraldDark,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (record?.contextTag != null) ...[
              const SizedBox(height: 2),
              Text(
                record!.contextTag!,
                style: TextStyle(
                  fontSize: 10,
                  color: context.appTextSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VitalInputSheet extends StatefulWidget {
  const _VitalInputSheet({
    required this.controller,
    required this.type,
  });

  final AppStateController controller;
  final VitalType type;

  @override
  State<_VitalInputSheet> createState() => _VitalInputSheetState();
}

class _VitalInputSheetState extends State<_VitalInputSheet> {
  final _valueController = TextEditingController();
  final _memoController = TextEditingController();
  String? _contextTag;
  String? _error;

  List<String> get _presets {
    switch (widget.type) {
      case VitalType.bloodGlucose:
        return const ['인슐린 전', '식전', '식후 2시간', '저혈당 의심'];
      case VitalType.respiratoryRate:
        return const ['수면 중', '안정 시'];
      case VitalType.weight:
        return const ['공복 측정', '병원 측정'];
    }
  }

  @override
  void initState() {
    super.initState();
    _contextTag = _presets.first;
    if (widget.type == VitalType.weight) {
      _valueController.text =
          widget.controller.selectedPet.weightKg.toStringAsFixed(1);
    }
  }

  @override
  void dispose() {
    _valueController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  void _save() {
    final parsed = double.tryParse(_valueController.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _error = '0보다 큰 수치를 입력해주세요.');
      return;
    }
    widget.controller.addVitalRecord(
      type: widget.type,
      value: parsed,
      contextTag: _contextTag,
      memo: _memoController.text.trim(),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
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
                '${widget.controller.selectedPet.name} ${widget.type.labelKo} 기록',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.appTextPrimary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: [
                  for (final tag in _presets)
                    ChoiceChip(
                      label: Text(tag),
                      selected: _contextTag == tag,
                      onSelected: (_) => setState(() => _contextTag = tag),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey('vital_value_field'),
                controller: _valueController,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                ],
                decoration: InputDecoration(
                  labelText: widget.type.labelKo,
                  suffixText: widget.type.unit,
                  hintText: widget.type == VitalType.bloodGlucose
                      ? '예: 165'
                      : '예: 5.4',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _memoController,
                decoration: const InputDecoration(
                  labelText: '메모 (선택)',
                  hintText: '예: 식사 잘 마침',
                  isDense: true,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.coralDark,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('save_vital_button'),
                  onPressed: _save,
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
                    '바이탈 저장하기',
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

/// 심장병 노령견·노령묘 보호자를 위한 30초 안정 시 호흡수(SRR) 원탭 카운터 시트
class _SrrCounterSheet extends StatefulWidget {
  const _SrrCounterSheet({required this.controller});

  final AppStateController controller;

  @override
  State<_SrrCounterSheet> createState() => _SrrCounterSheetState();
}

class _SrrCounterSheetState extends State<_SrrCounterSheet> {
  static const int _measureSeconds = 30;

  Timer? _timer;
  int _remainingSeconds = _measureSeconds;
  int _breathCount = 0;
  bool _isRunning = false;

  int get _estimatedBpm {
    final elapsed = _measureSeconds - _remainingSeconds;
    if (elapsed <= 0 || _breathCount == 0) return _breathCount * 2;
    return ((_breathCount / elapsed) * 60).round();
  }

  void _tapBreath() {
    if (!_isRunning && _remainingSeconds == _measureSeconds) {
      _startTimer();
    }
    if (_remainingSeconds == 0) return;
    setState(() => _breathCount++);
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _isRunning = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
        });
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _remainingSeconds = _measureSeconds;
      _breathCount = 0;
      _isRunning = false;
    });
  }

  void _save() {
    if (_breathCount <= 0) return;
    final bpm = _remainingSeconds == 0 ? _breathCount * 2 : _estimatedBpm;
    widget.controller.addVitalRecord(
      type: VitalType.respiratoryRate,
      value: bpm.toDouble(),
      contextTag: '수면 중',
      memo: '30초 타이머 측정 ($_breathCount회 탭)',
    );
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bpm = _remainingSeconds == 0 ? _breathCount * 2 : _estimatedBpm;
    final isHigh = bpm >= 30;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.appBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${widget.controller.selectedPet.name} 안정 시 호흡수(SRR) 측정',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.appTextPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '아이가 잠든 상태에서 가슴이 오르내릴 때마다 아래 버튼을 탭하세요 (30초 자동 환산).',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: context.appTextSecondary,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Column(
                  children: [
                    Text(
                      '$_remainingSeconds초',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: context.appTextPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '남은 시간',
                      style: TextStyle(
                        fontSize: 11,
                        color: context.appTextSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 36),
                Column(
                  children: [
                    Text(
                      '$bpm 회/분',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: isHigh
                            ? AppColors.coralDark
                            : AppColors.emeraldDark,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      isHigh ? '30회 이상 · 수의사 상담 권장' : '정상 범위 (<30회/분)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: isHigh
                            ? AppColors.coralDark
                            : AppColors.emeraldDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 76,
              child: FilledButton(
                key: const ValueKey('srr_tap_breath_button'),
                onPressed: _remainingSeconds > 0 ? _tapBreath : null,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.emerald,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: Text(
                  _breathCount == 0
                      ? '첫 호흡에 탭하여 30초 시작'
                      : '호흡 탭 ($_breathCount회)',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _reset,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appTextPrimary,
                      side: BorderSide(color: context.appBorder),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '초기화',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const ValueKey('save_srr_button'),
                    onPressed: _breathCount > 0 ? _save : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.textPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      '$bpm 회/분 기록 저장',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
