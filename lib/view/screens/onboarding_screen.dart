import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 신규 보호자를 위한 30초 3스텝 온보딩 (내 호칭 → 반려동물 → 첫 약품)
/// 하단 '샘플 데이터로 먼저 체험해 보기'로 즉시 데모 모드 진입도 가능하다.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0; // 0: 내 호칭 & 반려동물, 1: 첫 약품(선택)
  final _nicknameController = TextEditingController(text: '엄마');
  final _petNameController = TextEditingController();
  final _weightController = TextEditingController(text: '5.0');
  PetSpecies _species = PetSpecies.dog;

  final _medNameController = TextEditingController();
  final _medDosageController = TextEditingController(text: '1');
  final _medStockController = TextEditingController(text: '30');
  MedicationType _medType = MedicationType.pill;
  bool _isSubmitting = false;
  String? _errorText;

  @override
  void dispose() {
    _nicknameController.dispose();
    _petNameController.dispose();
    _weightController.dispose();
    _medNameController.dispose();
    _medDosageController.dispose();
    _medStockController.dispose();
    super.dispose();
  }

  void _goToStep2() {
    if (_petNameController.text.trim().isEmpty) {
      setState(() => _errorText = '반려동물 이름을 입력해주세요.');
      return;
    }
    final weight = double.tryParse(_weightController.text.trim());
    if (weight == null || weight <= 0) {
      setState(() => _errorText = '체중(kg)을 올바르게 입력해주세요.');
      return;
    }
    setState(() {
      _errorText = null;
      _step = 1;
    });
  }

  Future<void> _finish({bool skipMedication = false}) async {
    setState(() => _isSubmitting = true);
    final weight = double.tryParse(_weightController.text.trim()) ?? 5.0;
    final dosage = double.tryParse(_medDosageController.text.trim()) ?? 1.0;
    final stock = double.tryParse(_medStockController.text.trim()) ?? 30.0;

    await widget.controller.completeOnboarding(
      nickname: _nicknameController.text.trim().isEmpty
          ? '보호자'
          : _nicknameController.text.trim(),
      petName: _petNameController.text.trim(),
      species: _species,
      weightKg: weight,
      firstMedName: skipMedication ? null : _medNameController.text.trim(),
      firstMedType: _medType,
      firstMedDosage: dosage,
      firstMedUnit: _medType.defaultUnit,
      firstMedStock: stock,
    );
    if (mounted) {
      setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 상단 브랜드 & 단계 인디케이터
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.emeraldSoft,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.emeraldBorder),
                    ),
                    child: const Text(
                      'PetDose',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emeraldDark,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_step + 1} / 2 단계',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: context.appTextSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                _step == 0
                    ? '우리 아이 투약 기록,\n30초 만에 시작해요'
                    : '매일 챙기는 첫 약품이나\n수액을 등록해볼까요?',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: context.appTextPrimary,
                  letterSpacing: -0.6,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _step == 0
                    ? '가족과 실시간으로 공유하고, 주사 부위 로테이션과 재고 3일 전 알림을 자동으로 챙겨드려요.'
                    : '지금 바로 등록하거나, 건너뛰고 홈 화면에서 약봉투 자동 입력으로 추가할 수 있어요.',
                style: TextStyle(
                  fontSize: 13,
                  color: context.appTextSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),

              if (_step == 0) ...[
                Text(
                  '가족에게 표시될 내 호칭',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.appTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final preset in const ['엄마', '아빠', '언니', '오빠', '보호자'])
                      ChoiceChip(
                        label: Text(preset),
                        selected: _nicknameController.text.trim() == preset,
                        onSelected: (_) => setState(
                          () => _nicknameController.text = preset,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('onboarding_nickname_field'),
                  controller: _nicknameController,
                  decoration: const InputDecoration(
                    hintText: '직접 입력 (예: 엄마, 아빠)',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  '반려동물 정보',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.appTextPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final sp in PetSpecies.values) ...[
                      Expanded(
                        child: InkWell(
                          key: ValueKey('onboarding_species_${sp.value}'),
                          onTap: () => setState(() => _species = sp),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: _species == sp
                                  ? AppColors.emerald
                                  : context.appSurface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: _species == sp
                                    ? AppColors.emerald
                                    : context.appBorder,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  sp == PetSpecies.dog
                                      ? Icons.pets_rounded
                                      : Icons.cruelty_free_rounded,
                                  size: 18,
                                  color: _species == sp
                                      ? Colors.white
                                      : context.appTextSecondary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  sp.labelKo,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: _species == sp
                                        ? Colors.white
                                        : context.appTextPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (sp != PetSpecies.values.last)
                        const SizedBox(width: 10),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        key: const ValueKey('onboarding_pet_name_field'),
                        controller: _petNameController,
                        decoration: const InputDecoration(
                          labelText: '반려동물 이름',
                          hintText: '예: 보리, 초코',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('onboarding_pet_weight_field'),
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d*'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: '체중',
                          suffixText: 'kg',
                        ),
                      ),
                    ),
                  ],
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorText!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.coralDark,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('onboarding_next_button'),
                    onPressed: _goToStep2,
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
                      '다음으로',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('onboarding_demo_button'),
                    onPressed: _isSubmitting
                        ? null
                        : () => widget.controller.startDemoMode(),
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: const Text(
                      '샘플 데이터(초코·나비)로 먼저 체험해 보기',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appTextPrimary,
                      side: BorderSide(color: context.appBorder),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ] else ...[
                // 2단계: 첫 약품 선택 등록
                Wrap(
                  spacing: 8,
                  children: [
                    for (final type in MedicationType.values)
                      ChoiceChip(
                        label: Text(type.labelKo),
                        selected: _medType == type,
                        onSelected: (_) {
                          setState(() {
                            _medType = type;
                            _medDosageController.text = switch (type) {
                              MedicationType.pill => '1',
                              MedicationType.injection => '2.5',
                              MedicationType.fluid => '100',
                            };
                            _medStockController.text = switch (type) {
                              MedicationType.pill => '30',
                              MedicationType.injection => '40',
                              MedicationType.fluid => '1000',
                            };
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey('onboarding_med_name_field'),
                  controller: _medNameController,
                  decoration: InputDecoration(
                    labelText: '약품·수액 이름 (선택)',
                    hintText: _medType == MedicationType.fluid
                        ? '예: 하트만 피하수액'
                        : _medType == MedicationType.injection
                            ? '예: 캐닌슐린 (인슐린)'
                            : '예: 베트메딘 (심장약)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _medDosageController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: '1회 투여량',
                          suffixText: _medType.defaultUnit,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _medStockController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: '총 보유량',
                          suffixText: _medType.defaultUnit,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('onboarding_finish_button'),
                    onPressed: _isSubmitting ? null : () => _finish(),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      _isSubmitting ? '준비 중...' : 'PetDose 시작하기',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _step = 0),
                      child: const Text('이전 단계'),
                    ),
                    const Spacer(),
                    TextButton(
                      key: const ValueKey('onboarding_skip_med_button'),
                      onPressed: _isSubmitting
                          ? null
                          : () => _finish(skipMedication: true),
                      child: const Text('약품은 나중에 등록할게요'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
