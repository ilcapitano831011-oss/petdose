import '../../data/data.dart';

/// 기능 접근 권한 판단 결과
class EntitlementDecision {
  const EntitlementDecision.allowed()
      : isAllowed = true,
        requiredFeatureLabel = null;

  const EntitlementDecision.paywallRequired(this.requiredFeatureLabel)
      : isAllowed = false;

  final bool isAllowed;
  final String? requiredFeatureLabel;
}

/// [Core Layer] 무료 vs 연간 프로 구독 권한 검증 서비스.
/// - 무료: 반려동물 1마리, 약품 5개까지 무료 (만성질환 첫날 이탈 방지 & 습관 형성)
/// - 프로: 반려동물·약품 무제한 + 가족 2명 이상 실시간 공유 + 수의사 1페이지 PDF/QR 리포트
class SubscriptionService {
  const SubscriptionService({required this.repository});

  static const int freeMaxPets = 1;
  static const int freeMaxMedications = 5;

  final SubscriptionRepository repository;

  SubscriptionStatus get status => repository.getCurrentStatus();

  bool get isPro => status.isPro;

  EntitlementDecision checkCanAddPet(int currentPetCount) {
    if (isPro || currentPetCount < freeMaxPets) {
      return const EntitlementDecision.allowed();
    }
    return const EntitlementDecision.paywallRequired('다둥이 반려동물 무제한 등록');
  }

  EntitlementDecision checkCanAddMedication(int currentMedicationCount) {
    if (isPro || currentMedicationCount < freeMaxMedications) {
      return const EntitlementDecision.allowed();
    }
    return const EntitlementDecision.paywallRequired('약품 5개 초과 무제한 등록');
  }

  EntitlementDecision checkCanExportPdf() {
    if (isPro) {
      return const EntitlementDecision.allowed();
    }
    return const EntitlementDecision.paywallRequired('수의사 제출용 1페이지 PDF·QR 리포트');
  }

  EntitlementDecision checkCanInviteUnlimitedFamily(int currentMemberCount) {
    if (isPro || currentMemberCount < 2) {
      return const EntitlementDecision.allowed();
    }
    return const EntitlementDecision.paywallRequired('가족 2명 이상 무제한 실시간 공유');
  }

  Future<SubscriptionStatus> purchasePlan(SubscriptionPlan plan) =>
      repository.purchasePlan(plan);

  Future<SubscriptionStatus> restorePurchases() =>
      repository.restorePurchases();

  Future<SubscriptionStatus> resetToFree() => repository.resetToFree();
}
