import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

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
/// [prefs]가 주어지면 앱 재실행·새로고침 이후에도 Pro 구독 상태를 영속 유지한다.
class MockRevenueCatRepository implements SubscriptionRepository {
  MockRevenueCatRepository({
    SubscriptionStatus? initialStatus,
    this._prefs,
  }) {
    if (initialStatus != null) {
      _status = initialStatus;
    } else {
      _status = _loadPersisted() ?? const SubscriptionStatus.free();
    }
  }

  static const String _storageKey = 'petdose_subscription_status_v1';

  final SharedPreferences? _prefs;
  late SubscriptionStatus _status;

  SubscriptionStatus? _loadPersisted() {
    final raw = _prefs?.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return SubscriptionStatus.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist() async {
    await _prefs?.setString(_storageKey, jsonEncode(_status.toJson()));
  }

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
    await _persist();
    return _status;
  }

  @override
  Future<SubscriptionStatus> restorePurchases() async {
    final persisted = _loadPersisted();
    if (persisted != null) {
      _status = persisted;
    }
    return _status;
  }

  @override
  Future<SubscriptionStatus> resetToFree() async {
    _status = const SubscriptionStatus.free();
    await _persist();
    return _status;
  }
}
