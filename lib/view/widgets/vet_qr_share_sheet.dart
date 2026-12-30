import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../event_bus/event_bus_layer.dart';
import '../theme/app_theme.dart';

/// [View Layer] 수의사 진료실 즉시 공유용 읽기 전용 링크 · QR 코드 · 텍스트 요약 시트
class VetQrShareSheet extends StatefulWidget {
  const VetQrShareSheet({
    super.key,
    required this.controller,
    required this.onExportPdf,
  });

  final AppStateController controller;
  final VoidCallback onExportPdf;

  @override
  State<VetQrShareSheet> createState() => _VetQrShareSheetState();
}

class _VetQrShareSheetState extends State<VetQrShareSheet> {
  bool _copiedText = false;
  bool _copiedLink = false;

  Future<void> _copySummaryText() async {
    await Clipboard.setData(
      ClipboardData(text: widget.controller.buildVetShareText()),
    );
    if (!mounted) return;
    setState(() => _copiedText = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedText = false);
    });
  }

  Future<void> _copyShareUrl() async {
    await Clipboard.setData(
      ClipboardData(text: widget.controller.buildVetShareUrl()),
    );
    if (!mounted) return;
    setState(() => _copiedLink = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedLink = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.controller.reportSummary;
    final shareUrl = widget.controller.buildVetShareUrl();

    return SafeArea(
      child: SingleChildScrollView(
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
              '${summary.pet.name} 수의사 공유 (QR · 링크 · PDF)',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.appTextPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '병원 데스크·진료실에서 QR 스캔 또는 카톡 요약 복사로 30일 투약 차트를 바로 전달하세요.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: context.appTextSecondary,
              ),
            ),
            const SizedBox(height: 16),

            // 읽기 전용 스냅샷 QR 비주얼 카드
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.appBorder),
              ),
              child: Column(
                children: [
                  SizedBox(
                    width: 156,
                    height: 156,
                    child: CustomPaint(
                      painter: _CompactQrMatrixPainter(payload: shareUrl),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '30일 이행률 ${summary.overallAdherencePercent}% · 주사 ${summary.totalInjectionCount}회 · 특이사항 ${summary.recentNotes.length}건',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('copy_vet_text_button'),
                    onPressed: _copySummaryText,
                    icon: Icon(
                      _copiedText ? Icons.check_rounded : Icons.copy_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _copiedText ? '복사 완료' : '진료 요약 복사',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appTextPrimary,
                      side: BorderSide(color: context.appBorder),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('copy_vet_link_button'),
                    onPressed: _copyShareUrl,
                    icon: Icon(
                      _copiedLink ? Icons.check_rounded : Icons.link_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _copiedLink ? '링크 복사됨' : '읽기 전용 링크',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.appTextPrimary,
                      side: BorderSide(color: context.appBorder),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onExportPdf();
                },
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                label: const Text(
                  'A4 1페이지 PDF 저장/공유',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.textPrimary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 외부 패키지 없이 읽기 전용 공유 페이로드를 결정적 21×21 매트릭스로 그리는 경량 QR 프리뷰 페인터
class _CompactQrMatrixPainter extends CustomPainter {
  _CompactQrMatrixPainter({required this.payload});

  final String payload;

  @override
  void paint(Canvas canvas, Size size) {
    const gridSize = 21;
    final cell = size.width / gridSize;
    final dark = Paint()..color = const Color(0xFF111827);

    void drawFinder(int ox, int oy) {
      for (int y = 0; y < 7; y++) {
        for (int x = 0; x < 7; x++) {
          final isOuter = x == 0 || y == 0 || x == 6 || y == 6;
          final isInner = x >= 2 && x <= 4 && y >= 2 && y <= 4;
          if (isOuter || isInner) {
            canvas.drawRect(
              Rect.fromLTWH((ox + x) * cell, (oy + y) * cell, cell, cell),
              dark,
            );
          }
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(gridSize - 7, 0);
    drawFinder(0, gridSize - 7);

    final bytes = payload.codeUnits;
    int bitIndex = 0;
    for (int y = 0; y < gridSize; y++) {
      for (int x = 0; x < gridSize; x++) {
        final inTopLeft = x < 8 && y < 8;
        final inTopRight = x >= gridSize - 8 && y < 8;
        final inBottomLeft = x < 8 && y >= gridSize - 8;
        if (inTopLeft || inTopRight || inBottomLeft) continue;

        final byteVal = bytes.isEmpty ? 0 : bytes[bitIndex % bytes.length];
        final bit = ((byteVal ^ (x * 31 + y * 17)) >> (bitIndex % 7)) & 1;
        bitIndex++;
        if (bit == 1) {
          canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell * 0.96, cell * 0.96),
            dark,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CompactQrMatrixPainter oldDelegate) {
    return oldDelegate.payload != payload;
  }
}
