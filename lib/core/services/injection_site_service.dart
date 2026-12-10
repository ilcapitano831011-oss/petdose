import '../../data/models/models.dart';

/// [Core Layer] 주사/피하수액 부위 로테이션 자동 추천 및 분포 집계 서비스
class InjectionSiteService {
  const InjectionSiteService();

  static const List<InjectionSite> _rotationOrder = [
    InjectionSite.leftShoulder,
    InjectionSite.rightShoulder,
    InjectionSite.leftBack,
    InjectionSite.rightBack,
  ];

  /// 직전 투약 부위를 기준으로 다음 반대쪽 부위를 자동 추천한다.
  ///
  /// 로테이션 규칙 (매 회 좌↔우 반대쪽 + 어깨/등 교대):
  /// - 왼쪽 어깨 → 오른쪽 어깨 → 왼쪽 등 → 오른쪽 등 → 왼쪽 어깨
  ///
  /// [avoidedSites]에 등록된 부위(부음/통증 주의)는 자동으로 건너뛰고
  /// 가장 안전한 다음 부위를 추천한다. (4곳 모두 피하기 설정 시 기본 로테이션 반환)
  InjectionSite recommendNextSite(
    InjectionSite? lastSite, {
    Set<InjectionSite> avoidedSites = const {},
  }) {
    final startIdx = lastSite == null
        ? 0
        : (_rotationOrder.indexOf(lastSite) + 1) % _rotationOrder.length;

    for (int offset = 0; offset < _rotationOrder.length; offset++) {
      final candidate = _rotationOrder[(startIdx + offset) % _rotationOrder.length];
      if (!avoidedSites.contains(candidate)) {
        return candidate;
      }
    }
    return _rotationOrder[startIdx];
  }

  /// 주어진 로그 목록에서 가장 최근 주사/수액 기록을 반환한다.
  DoseLog? findLatestInjectionLog(List<DoseLog> logs) {
    DoseLog? latest;
    for (final log in logs) {
      if (log.injectionSite == null) continue;
      if (latest == null || log.administeredAt.isAfter(latest.administeredAt)) {
        latest = log;
      }
    }
    return latest;
  }

  /// 지정 기간 내 주사 부위별 사용 횟수 집계 (4부위 모두 키 포함)
  Map<InjectionSite, int> countSiteDistribution(
    List<DoseLog> logs, {
    required DateTime since,
  }) {
    final counts = {
      for (final site in InjectionSite.values) site: 0,
    };
    for (final log in logs) {
      final site = log.injectionSite;
      if (site != null && !log.administeredAt.isBefore(since)) {
        counts[site] = (counts[site] ?? 0) + 1;
      }
    }
    return counts;
  }
}
