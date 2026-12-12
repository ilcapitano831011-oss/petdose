import '../models/subscription.dart';

/// [Data Layer] RevenueCat 구독 연동 인터페이스.
/// 추후 `purchases_flutter` SDK 구현체만 연결하면 Core/EventBus/View 변경 없이 실결제로 전환된다.
abstract class SubscriptionRepository {
  static const String proEntitlementId = 'petdose_pro';

  SubscriptionStatus getCurrentStatus();

  Future<SubscriptionStatus> purchasePlan(SubscriptionPlan plan);

  Future<SubscriptionStatus> restorePurchases();

  /// 개발/테스트용 무료 플랜 초기화
  Future<SubscriptionStatus> resetToFree();
}

/// Phase 4 로컬/웹/테스트 및 출시 전 검증용 RevenueCat 어댑터 구현체.
class MockRevenueCatRepository implements SubscriptionRepository {
  MockRevenueCatRepository({SubscriptionStatus? initialStatus})
      : _status = initialStatus ?? const SubscriptionStatus.free();

  SubscriptionStatus _status;

  @override
  SubscriptionStatus getCurrentStatus() => _status;

  @override
  Future<SubscriptionStatus> purchasePlan(SubscriptionPlan plan) async {
    final now = DateTime.now();
    _status = SubscriptionStatus(
      tier: SubscriptionTier.pro,
      activePlan: plan,
      isTrial: plan == SubscriptionPlan.annual,
      expiresAt: plan == SubscriptionPlan.annual
          ? now.add(const Duration(days: 365))
          : now.add(const Duration(days: 30)),
    );
    return _status;
  }

  @override
  Future<SubscriptionStatus> restorePurchases() async {
    return _status;
  }

  @override
  Future<SubscriptionStatus> resetToFree() async {
    _status = const SubscriptionStatus.free();
    return _status;
  }
}
