import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../theme/app_theme.dart';

/// 반려동물(강아지/고양이) 등쪽 실루엣 위 4개 주사·피하수액 부위 비주얼 맵.
/// 직전 부위와 반대쪽 추천 부위를 직관적으로 하이라이트한다.
class PetSilhouetteMap extends StatelessWidget {
  const PetSilhouetteMap({
    super.key,
    required this.species,
    required this.recommendedSite,
    required this.onSiteTap,
    this.lastUsedSite,
    this.selectedSite,
    this.siteCounts,
    this.height = 290,
  });

  final PetSpecies species;
  final InjectionSite recommendedSite;
  final InjectionSite? lastUsedSite;
  final InjectionSite? selectedSite;
  final Map<InjectionSite, int>? siteCounts;
  final ValueChanged<InjectionSite> onSiteTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;

          return Stack(
            children: [
              // 머리/꼬리 방향 안내 라벨
              Positioned(
                top: 10,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    '머리 방향 (${species.labelKo} 등쪽 기준)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ),
              // 좌/우 방위 표시
              const Positioned(
                left: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Text(
                    '좌\n(L)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ),
              const Positioned(
                right: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Text(
                    '우\n(R)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ),
              // 반려동물 등쪽 실루엣 페인터
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: CustomPaint(
                    painter: _PetDorsalSilhouettePainter(species: species),
                  ),
                ),
              ),
              // 4개 인터랙티브 주사 부위 노드
              _buildSitePin(
                site: InjectionSite.leftShoulder,
                left: w * 0.25,
                top: h * 0.37,
              ),
              _buildSitePin(
                site: InjectionSite.rightShoulder,
                left: w * 0.75,
                top: h * 0.37,
              ),
              _buildSitePin(
                site: InjectionSite.leftBack,
                left: w * 0.25,
                top: h * 0.67,
              ),
              _buildSitePin(
                site: InjectionSite.rightBack,
                left: w * 0.75,
                top: h * 0.67,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSitePin({
    required InjectionSite site,
    required double left,
    required double top,
  }) {
    final isRecommended = site == recommendedSite;
    final isLastUsed = site == lastUsedSite;
    final isSelected = site == selectedSite;
    final count = siteCounts?[site];

    const pinWidth = 104.0;
    const pinHeight = 56.0;

    return Positioned(
      left: left - pinWidth / 2,
      top: top - pinHeight / 2,
      width: pinWidth,
      height: pinHeight,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('injection_site_${site.value}'),
          onTap: () => onSiteTap(site),
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.textPrimary
                  : isRecommended
                      ? AppColors.emeraldSoft
                      : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? AppColors.textPrimary
                    : isRecommended
                        ? AppColors.emerald
                        : isLastUsed
                            ? AppColors.textSecondary
                            : AppColors.border,
                width: (isRecommended || isSelected) ? 2 : 1,
              ),
              boxShadow: [
                if (isRecommended || isSelected)
                  BoxShadow(
                    color: (isSelected
                            ? AppColors.textPrimary
                            : AppColors.emerald)
                        .withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isRecommended && !isSelected)
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: const BoxDecoration(
                          color: AppColors.emerald,
                          shape: BoxShape.circle,
                        ),
                      ),
                    Text(
                      site.labelKo,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? Colors.white
                            : isRecommended
                                ? AppColors.emeraldDark
                                : AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  isRecommended
                      ? '다음 추천'
                      : isLastUsed
                          ? '직전 투약'
                          : count != null
                              ? '30일 $count회'
                              : '탭하여 선택',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.8)
                        : isRecommended
                            ? AppColors.emeraldDark
                            : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 강아지 / 고양이 등쪽(Dorsal View) 미니멀 해부학 실루엣 페인터
class _PetDorsalSilhouettePainter extends CustomPainter {
  _PetDorsalSilhouettePainter({required this.species});

  final PetSpecies species;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final h = size.height;

    final bodyFill = Paint()
      ..color = const Color(0xFFE5E7EB).withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;

    final bodyStroke = Paint()
      ..color = const Color(0xFFD1D5DB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    final spineLine = Paint()
      ..color = const Color(0xFF9CA3AF).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // 1. 몸통 (등쪽 타원형 토르소)
    final torsoRect = Rect.fromCenter(
      center: Offset(cx, h * 0.56),
      width: species == PetSpecies.dog ? 96 : 82,
      height: h * 0.56,
    );
    final torsoRRect = RRect.fromRectAndRadius(
      torsoRect,
      Radius.circular(species == PetSpecies.dog ? 44 : 38),
    );
    canvas.drawRRect(torsoRRect, bodyFill);
    canvas.drawRRect(torsoRRect, bodyStroke);

    // 2. 머리
    final headCenter = Offset(cx, h * 0.19);
    final headRadius = species == PetSpecies.dog ? 24.0 : 21.0;
    canvas.drawCircle(headCenter, headRadius, bodyFill);
    canvas.drawCircle(headCenter, headRadius, bodyStroke);

    // 3. 귀 (강아지: 둥글게 늘어진 귀 / 고양이: 뾰족한 삼각 귀)
    if (species == PetSpecies.dog) {
      final leftEar = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx - 24, h * 0.21),
          width: 14,
          height: 26,
        ),
        const Radius.circular(8),
      );
      final rightEar = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx + 24, h * 0.21),
          width: 14,
          height: 26,
        ),
        const Radius.circular(8),
      );
      canvas.drawRRect(leftEar, bodyFill);
      canvas.drawRRect(leftEar, bodyStroke);
      canvas.drawRRect(rightEar, bodyFill);
      canvas.drawRRect(rightEar, bodyStroke);
    } else {
      final leftEarPath = Path()
        ..moveTo(cx - 18, h * 0.14)
        ..lineTo(cx - 24, h * 0.04)
        ..lineTo(cx - 6, h * 0.11)
        ..close();
      final rightEarPath = Path()
        ..moveTo(cx + 18, h * 0.14)
        ..lineTo(cx + 24, h * 0.04)
        ..lineTo(cx + 6, h * 0.11)
        ..close();
      canvas.drawPath(leftEarPath, bodyFill);
      canvas.drawPath(leftEarPath, bodyStroke);
      canvas.drawPath(rightEarPath, bodyFill);
      canvas.drawPath(rightEarPath, bodyStroke);
    }

    // 4. 꼬리
    final tailPath = Path()
      ..moveTo(cx, h * 0.84)
      ..quadraticBezierTo(
        cx + (species == PetSpecies.cat ? 18 : 8),
        h * 0.93,
        cx + (species == PetSpecies.cat ? 6 : 2),
        h * 0.97,
      );
    canvas.drawPath(
      tailPath,
      Paint()
        ..color = const Color(0xFFD1D5DB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = species == PetSpecies.cat ? 5 : 6
        ..strokeCap = StrokeCap.round,
    );

    // 5. 척추 중앙선 점선 가이드 (좌/우 구분 시각화)
    double y = h * 0.32;
    while (y < h * 0.80) {
      canvas.drawLine(Offset(cx, y), Offset(cx, y + 6), spineLine);
      y += 12;
    }
  }

  @override
  bool shouldRepaint(covariant _PetDorsalSilhouettePainter oldDelegate) {
    return oldDelegate.species != species;
  }
}
