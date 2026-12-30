/// 구독 등급 (무료 vs 프로)
enum SubscriptionTier {
  free('free', '무료'),
  pro('pro', 'Pro');

  const SubscriptionTier(this.value, this.labelKo);

  final String value;
  final String labelKo;
}

/// RevenueCat 구독 상품 플랜 (연간 구독 주력)
enum SubscriptionPlan {
  annual(
    productId: 'petdose_pro_annual',
    titleKo: '연간 프로 구독',
    priceDisplayKo: '₩34,800 / 년',
    monthlyEquivalentKo: '월 ₩2,900',
    badgeKo: 'BEST · 45% 할인',
    trialLabelKo: '7일 무료 체험 포함',
  ),
  monthly(
    productId: 'petdose_pro_monthly',
    titleKo: '월간 프로 구독',
    priceDisplayKo: '₩4,900 / 월',
    monthlyEquivalentKo: '매월 자동 갱신',
    badgeKo: null,
    trialLabelKo: '언제든 해지 가능',
  );

  const SubscriptionPlan({
    required this.productId,
    required this.titleKo,
    required this.priceDisplayKo,
    required this.monthlyEquivalentKo,
    required this.badgeKo,
    required this.trialLabelKo,
  });

  final String productId;
  final String titleKo;
  final String priceDisplayKo;
  final String monthlyEquivalentKo;
  final String? badgeKo;
  final String trialLabelKo;
}

/// 현재 사용자 구독 상태 모델
class SubscriptionStatus {
  const SubscriptionStatus({
    required this.tier,
    this.activePlan,
    this.isTrial = false,
    this.expiresAt,
  });

  const SubscriptionStatus.free()
      : tier = SubscriptionTier.free,
        activePlan = null,
        isTrial = false,
        expiresAt = null;

  final SubscriptionTier tier;
  final SubscriptionPlan? activePlan;
  final bool isTrial;
  final DateTime? expiresAt;

  bool get isPro => tier == SubscriptionTier.pro;

  factory SubscriptionStatus.fromJson(Map<String, dynamic> json) {
    final tierValue = json['tier'] as String?;
    final planId = json['active_plan'] as String?;
    final expiresRaw = json['expires_at'] as String?;
    SubscriptionPlan? plan;
    if (planId != null) {
      for (final candidate in SubscriptionPlan.values) {
        if (candidate.productId == planId) {
          plan = candidate;
          break;
        }
      }
    }
    return SubscriptionStatus(
      tier: tierValue == SubscriptionTier.pro.value
          ? SubscriptionTier.pro
          : SubscriptionTier.free,
      activePlan: plan,
      isTrial: json['is_trial'] as bool? ?? false,
      expiresAt: expiresRaw != null ? DateTime.tryParse(expiresRaw) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'tier': tier.value,
      'active_plan': activePlan?.productId,
      'is_trial': isTrial,
      'expires_at': expiresAt?.toIso8601String(),
    };
  }
}
