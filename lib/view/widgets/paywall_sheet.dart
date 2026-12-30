import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] Phase 4 연간 구독 주력 페이월 UI (RevenueCat 연동 인터페이스 연결)
class PaywallSheet extends StatefulWidget {
  const PaywallSheet({
    super.key,
    required this.controller,
    this.featureLabel,
  });

  final AppStateController controller;
  final String? featureLabel;

  @override
  State<PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends State<PaywallSheet> {
  SubscriptionPlan _selectedPlan = SubscriptionPlan.annual;
  bool _isProcessing = false;

  Future<void> _handlePurchase() async {
    setState(() => _isProcessing = true);
    await widget.controller.purchasePlan(_selectedPlan);
    if (!mounted) return;
    setState(() => _isProcessing = false);
    Navigator.of(context).pop();
  }

  Future<void> _handleRestore() async {
    setState(() => _isProcessing = true);
    final status = await widget.controller.restorePurchases();
    if (!mounted) return;
    setState(() => _isProcessing = false);
    if (status.isPro) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 2),
          content: Text('복원할 기존 구독 내역이 없어요.'),
        ),
      );
    }
  }

  Future<void> _handleResetFree() async {
    setState(() => _isProcessing = true);
    await widget.controller.resetToFree();
    if (!mounted) return;
    setState(() => _isProcessing = false);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.controller.subscriptionStatus;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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

            // 상단 Pro 배지
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.emerald,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'PetDose Pro',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 10),

            Text(
              status.isPro
                  ? 'PetDose Pro가 활성화되어 있어요'
                  : '노령 반려동물 케어,\n놓치지 않고 가족과 함께',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
                height: 1.25,
              ),
            ),
            if (widget.featureLabel != null && !status.isPro) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.emeraldBorder),
                ),
                child: Text(
                  '"${widget.featureLabel}" 기능은 Pro에서 무제한 이용할 수 있어요.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.emeraldDark,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),

            // 무료 vs Pro 혜택 비교
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                children: [
                  _BenefitRow(
                    title: '다둥이 반려동물 · 약품 무제한 등록',
                    subtitle: '무료: 1마리 · 약 5개 무료 → Pro 다둥이·약품 무제한',
                  ),
                  SizedBox(height: 10),
                  _BenefitRow(
                    title: '가족 무제한 실시간 동기화 & 원격 푸시',
                    subtitle: '엄마·아빠·가족 전원 실시간 중복 투약 방지 알림',
                  ),
                  SizedBox(height: 10),
                  _BenefitRow(
                    title: '수의사 제출용 1페이지 PDF · QR 리포트',
                    subtitle: '30일 이행률·주사 분포·바이탈·증상 메모 즉시 공유',
                  ),
                  SizedBox(height: 10),
                  _BenefitRow(
                    title: '재고 3일 전 자동 푸시 알림',
                    subtitle: '인슐린·심장약·피하수액 떨어지기 전 미리 알림',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (status.isPro) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.emeraldBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '이용 중인 플랜: ${status.activePlan?.titleKo ?? "연간 프로 구독"}${status.isTrial ? " (7일 무료 체험)" : ""}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.emeraldDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '모든 무제한 기능과 1페이지 PDF 리포트가 열려 있어요.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.emeraldDark,
                      ),
                    ),
                  ],
                ),
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const ValueKey('reset_free_button'),
                    onPressed: _isProcessing ? null : _handleResetFree,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      '무료 플랜으로 전환 (디버그 전용)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ] else ...[
              // 연간 구독 (주력) vs 월간 구독 선택 카드
              for (final plan in SubscriptionPlan.values) ...[
                _PlanOptionTile(
                  plan: plan,
                  isSelected: _selectedPlan == plan,
                  onTap: () => setState(() => _selectedPlan = plan),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 6),

              // 주력 CTA 버튼
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('purchase_pro_button'),
                  onPressed: _isProcessing ? null : _handlePurchase,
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
                    _isProcessing
                        ? '처리 중...'
                        : _selectedPlan == SubscriptionPlan.annual
                            ? '7일 무료 체험 시작하기 (${_selectedPlan.monthlyEquivalentKo})'
                            : '월간 프로 구독 시작하기 (${_selectedPlan.priceDisplayKo})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  TextButton(
                    onPressed: _isProcessing ? null : _handleRestore,
                    child: const Text(
                      '구매 복원',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const Text(
                    '·',
                    style: TextStyle(color: AppColors.textTertiary),
                  ),
                  const Text(
                    '무료 체험 중 언제든 위약금 없이 해지 · 이용약관 · 개인정보처리방침',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(
            Icons.check_circle_rounded,
            size: 18,
            color: AppColors.emerald,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PlanOptionTile extends StatelessWidget {
  const _PlanOptionTile({
    required this.plan,
    required this.isSelected,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: ValueKey('plan_${plan.productId}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.emeraldSoft : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.emerald : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: isSelected ? AppColors.emeraldDark : AppColors.textTertiary,
              size: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        plan.titleKo,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (plan.badgeKo != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.emerald,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            plan.badgeKo!,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    plan.trialLabelKo,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  plan.monthlyEquivalentKo,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  plan.priceDisplayKo,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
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
