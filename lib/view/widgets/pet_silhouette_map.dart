import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../theme/app_theme.dart';

/// 반려동물(강아지/고양이) 등쪽 실루엣 위 4개 주사·피하수액 부위 비주얼 맵.
/// 직전 부위의 반대쪽 추천 부위(에메랄드)와 부음/피하기 부위(코랄 레드)를 직관적으로 표시한다.
class PetSilhouetteMap extends StatelessWidget {
  const PetSilhouetteMap({
    super.key,
    required this.species,
    required this.recommendedSite,
    required this.onSiteTap,
    this.lastUsedSite,
    this.avoidedSites = const {},
    this.selectedSite,
    this.siteCounts,
    this.height = 280,
  });

  final PetSpecies species;
  final InjectionSite recommendedSite;
  final InjectionSite? lastUsedSite;
  final Set<InjectionSite> avoidedSites;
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
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: CustomPaint(
                    painter: _PetDorsalSilhouettePainter(species: species),
                  ),
                ),
              ),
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
    final isAvoided = avoidedSites.contains(site);
    final isRecommended = site == recommendedSite && !isAvoided;
    final isLastUsed = site == lastUsedSite;
    final isSelected = site == selectedSite;
    final count = siteCounts?[site];

    const pinWidth = 112.0;
    const pinHeight = 56.0;

    final Color bgColor;
    final Color borderColor;
    final Color titleColor;
    final Color subColor;
    final String subLabel;

    if (isSelected) {
      bgColor = AppColors.textPrimary;
      borderColor = AppColors.textPrimary;
      titleColor = Colors.white;
      subColor = Colors.white.withValues(alpha: 0.8);
      subLabel = '선택됨';
    } else if (isAvoided) {
      bgColor = AppColors.coralSoft;
      borderColor = AppColors.coral;
      titleColor = AppColors.coralDark;
      subColor = AppColors.coralDark;
      subLabel = '부음·피하기';
    } else if (isRecommended) {
      bgColor = AppColors.emeraldSoft;
      borderColor = AppColors.emerald;
      titleColor = AppColors.emeraldDark;
      subColor = AppColors.emeraldDark;
      subLabel = '다음 추천';
    } else {
      bgColor = AppColors.surface;
      borderColor = isLastUsed ? AppColors.textSecondary : AppColors.border;
      titleColor = AppColors.textPrimary;
      subColor = AppColors.textSecondary;
      subLabel = isLastUsed
          ? '직전 투약'
          : count != null
              ? '30일 $count회'
              : '탭하여 선택';
    }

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
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: (isRecommended || isSelected || isAvoided) ? 2 : 1,
              ),
              boxShadow: [
                if (isRecommended || isSelected)
                  BoxShadow(
                    color: (isSelected
                            ? AppColors.textPrimary
                            : AppColors.emerald)
                        .withValues(alpha: 0.16),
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
                    if (isAvoided)
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: const BoxDecoration(
                          color: AppColors.coral,
                          shape: BoxShape.circle,
                        ),
                      )
                    else if (isRecommended && !isSelected)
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
                        color: titleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: subColor,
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

/// 원페이지 하단 '30일 수의사 요약' 카드에 들어가는 컴팩트 가로형 미니 실루엣 + 4개 상태 점
class MiniPetSilhouetteSummary extends StatelessWidget {
  const MiniPetSilhouetteSummary({
    super.key,
    required this.species,
    required this.recommendedSite,
    required this.lastUsedSite,
    required this.avoidedSites,
    required this.onTap,
  });

  final PetSpecies species;
  final InjectionSite recommendedSite;
  final InjectionSite? lastUsedSite;
  final Set<InjectionSite> avoidedSites;
  final VoidCallback onTap;

  Color _dotColor(InjectionSite site) {
    if (avoidedSites.contains(site)) return AppColors.coral;
    if (site == recommendedSite) return AppColors.emerald;
    if (site == lastUsedSite) return AppColors.textPrimary;
    return const Color(0xFF9CA3AF);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('mini_silhouette_trigger'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 98,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Expanded(
              child: CustomPaint(
                size: Size.infinite,
                painter: _HorizontalMiniPetPainter(
                  species: species,
                  leftShoulderColor: _dotColor(InjectionSite.leftShoulder),
                  rightShoulderColor: _dotColor(InjectionSite.rightShoulder),
                  leftBackColor: _dotColor(InjectionSite.leftBack),
                  rightBackColor: _dotColor(InjectionSite.rightBack),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '다음: ${recommendedSite.labelKo}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.emeraldDark,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 14,
                  color: AppColors.textTertiary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HorizontalMiniPetPainter extends CustomPainter {
  _HorizontalMiniPetPainter({
    required this.species,
    required this.leftShoulderColor,
    required this.rightShoulderColor,
    required this.leftBackColor,
    required this.rightBackColor,
  });

  final PetSpecies species;
  final Color leftShoulderColor;
  final Color rightShoulderColor;
  final Color leftBackColor;
  final Color rightBackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final w = size.width;
    final fill = Paint()
      ..color = const Color(0xFFE5E7EB).withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = const Color(0xFFCBD5E1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    // 머리 (좌측)
    final headCenter = Offset(w * 0.20, cy);
    final headR = species == PetSpecies.dog ? 13.0 : 11.5;
    canvas.drawCircle(headCenter, headR, fill);
    canvas.drawCircle(headCenter, headR, stroke);

    // 귀
    if (species == PetSpecies.dog) {
      for (final dy in [-12.0, 12.0]) {
        final ear = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(w * 0.22, cy + dy),
            width: 12,
            height: 7,
          ),
          const Radius.circular(4),
        );
        canvas.drawRRect(ear, fill);
        canvas.drawRRect(ear, stroke);
      }
    } else {
      final topEar = Path()
        ..moveTo(w * 0.18, cy - 10)
        ..lineTo(w * 0.12, cy - 18)
        ..lineTo(w * 0.24, cy - 10)
        ..close();
      final botEar = Path()
        ..moveTo(w * 0.18, cy + 10)
        ..lineTo(w * 0.12, cy + 18)
        ..lineTo(w * 0.24, cy + 10)
        ..close();
      canvas.drawPath(topEar, fill);
      canvas.drawPath(topEar, stroke);
      canvas.drawPath(botEar, fill);
      canvas.drawPath(botEar, stroke);
    }

    // 몸통 (가로 타원)
    final bodyRect = Rect.fromCenter(
      center: Offset(w * 0.56, cy),
      width: w * 0.52,
      height: species == PetSpecies.dog ? 38 : 34,
    );
    final bodyRRect = RRect.fromRectAndRadius(
      bodyRect,
      const Radius.circular(18),
    );
    canvas.drawRRect(bodyRRect, fill);
    canvas.drawRRect(bodyRRect, stroke);

    // 꼬리 (우측)
    final tail = Path()
      ..moveTo(bodyRect.right, cy)
      ..quadraticBezierTo(w * 0.90, cy - 6, w * 0.94, cy - 2);
    canvas.drawPath(
      tail,
      Paint()
        ..color = const Color(0xFFCBD5E1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round,
    );

    // 4개 부위 컬러 점 (위=좌, 아래=우 / 앞=어깨, 뒤=등)
    void drawDot(Offset pos, Color color) {
      canvas.drawCircle(
        pos,
        5.5,
        Paint()..color = Colors.white,
      );
      canvas.drawCircle(
        pos,
        4.2,
        Paint()..color = color,
      );
    }

    drawDot(Offset(w * 0.44, cy - 9), leftShoulderColor);
    drawDot(Offset(w * 0.44, cy + 9), rightShoulderColor);
    drawDot(Offset(w * 0.68, cy - 9), leftBackColor);
    drawDot(Offset(w * 0.68, cy + 9), rightBackColor);
  }

  @override
  bool shouldRepaint(covariant _HorizontalMiniPetPainter oldDelegate) {
    return oldDelegate.species != species ||
        oldDelegate.leftShoulderColor != leftShoulderColor ||
        oldDelegate.rightShoulderColor != rightShoulderColor ||
        oldDelegate.leftBackColor != leftBackColor ||
        oldDelegate.rightBackColor != rightBackColor;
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

    final headCenter = Offset(cx, h * 0.19);
    final headRadius = species == PetSpecies.dog ? 24.0 : 21.0;
    canvas.drawCircle(headCenter, headRadius, bodyFill);
    canvas.drawCircle(headCenter, headRadius, bodyStroke);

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
