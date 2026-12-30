import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/models.dart';
import '../models/vet_report_summary.dart';

/// [Core Layer] 수의사 제출용 1페이지 요약 PDF 생성 및 저장/공유 서비스.
/// 로컬 번들 한글 폰트(NanumGothic TTF)를 최우선 로드해 오프라인·병원 지하에서도
/// 한글 깨짐 없이 100% 안정적으로 1페이지 A4 리포트를 생성한다.
class PdfReportService {
  const PdfReportService();

  static const String _regularFontAsset = 'assets/fonts/NanumGothic-Regular.ttf';
  static const String _boldFontAsset = 'assets/fonts/NanumGothic-Bold.ttf';

  /// 수의사 제출용 1페이지 A4 PDF 바이트 생성
  Future<Uint8List> buildOnePageVetPdf(
    VetReportSummary summary, {
    bool loadGoogleFonts = true,
  }) async {
    pw.Font regularFont = pw.Font.helvetica();
    pw.Font boldFont = pw.Font.helveticaBold();

    // 1순위: 앱에 번들링된 로컬 NanumGothic TTF 로드 (오프라인 100% 보장)
    bool loadedBundledFont = false;
    try {
      final regularData = await rootBundle.load(_regularFontAsset);
      final boldData = await rootBundle.load(_boldFontAsset);
      regularFont = pw.Font.ttf(regularData);
      boldFont = pw.Font.ttf(boldData);
      loadedBundledFont = true;
    } catch (_) {
      loadedBundledFont = false;
    }

    // 2순위: 번들 로드 불가 시에만 네트워크 Google Fonts 시도
    if (!loadedBundledFont && loadGoogleFonts) {
      try {
        regularFont = await PdfGoogleFonts.notoSansKRRegular();
        boldFont = await PdfGoogleFonts.notoSansKRBold();
      } catch (_) {
        // 헤드리스/오프라인 폴백
      }
    }

    final doc = pw.Document(
      title: 'PetDose 30-Day Vet Report - ${summary.pet.name}',
      author: 'PetDose',
    );

    final baseStyle = pw.TextStyle(font: regularFont, fontSize: 10);
    final boldStyle = pw.TextStyle(font: boldFont, fontSize: 10);
    final pet = summary.pet;
    final avoidedSet = pet.avoidedSites.toSet();
    final isHighAdherence = summary.overallAdherencePercent >= 85;
    final accentColor = isHighAdherence
        ? PdfColor.fromHex('#10B981')
        : PdfColor.fromHex('#EF4444');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // 1. 리포트 헤더
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'PetDose 수의사 제출용 30일 투약 요약',
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 18,
                          color: PdfColor.fromHex('#111827'),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        '${pet.name} (${pet.species.labelKo} / ${pet.weightKg.toStringAsFixed(1)}kg)  |  기간: ${_fmtPeriod(summary.periodStart, summary.periodEnd)}',
                        style: baseStyle.copyWith(
                          color: PdfColor.fromHex('#6B7280'),
                        ),
                      ),
                    ],
                  ),
                  pw.Text(
                    '출력일: ${_fmtDate(DateTime.now())}',
                    style: baseStyle.copyWith(
                      fontSize: 9,
                      color: PdfColor.fromHex('#6B7280'),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
              pw.Divider(color: PdfColor.fromHex('#E5E7EB'), thickness: 1),
              pw.SizedBox(height: 14),

              // 2. 핵심 KPI 요약 바 (이행률 / 총 주사 횟수 / 특이사항 건수)
              pw.Row(
                children: [
                  pw.Expanded(
                    child: _kpiBox(
                      title: '최근 30일 투약 이행률',
                      value: '${summary.overallAdherencePercent}%',
                      subtitle:
                          '${summary.totalCompletedDoses} / ${summary.totalExpectedDoses}회 완료',
                      valueColor: accentColor,
                      boldFont: boldFont,
                      regularFont: regularFont,
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: _kpiBox(
                      title: '주사·피하수액 총 기록',
                      value: '${summary.totalInjectionCount}회',
                      subtitle: '다음 추천: ${summary.recommendedNextSite.labelKo}',
                      valueColor: PdfColor.fromHex('#111827'),
                      boldFont: boldFont,
                      regularFont: regularFont,
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: _kpiBox(
                      title: '특이사항 관찰 메모',
                      value: '${summary.recentNotes.length}건',
                      subtitle: avoidedSet.isEmpty
                          ? '주사 부위 이상 없음'
                          : '피하기 부위 ${avoidedSet.length}곳 표시',
                      valueColor: summary.recentNotes.isEmpty
                          ? PdfColor.fromHex('#111827')
                          : PdfColor.fromHex('#DC2626'),
                      boldFont: boldFont,
                      regularFont: regularFont,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),

              // 3. 약품별 투약 이행 현황 테이블
              pw.Text(
                '1. 약품별 30일 투약 이행 및 잔여 재고',
                style: boldStyle.copyWith(fontSize: 12),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headerStyle: boldStyle.copyWith(
                  fontSize: 9,
                  color: PdfColors.white,
                ),
                headerDecoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#111827'),
                ),
                cellStyle: baseStyle.copyWith(fontSize: 9),
                cellPadding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                border: pw.TableBorder.all(
                  color: PdfColor.fromHex('#E5E7EB'),
                  width: 0.6,
                ),
                headers: const ['약품명', '유형', '1회 용량', '잔여 재고', '30일 이행률'],
                data: [
                  for (final stat in summary.medicationStats)
                    [
                      stat.medication.recurrenceBadgeKo.isEmpty
                          ? stat.medication.name
                          : '${stat.medication.name} (${stat.medication.recurrenceBadgeKo})',
                      stat.medication.type.labelKo,
                      stat.medication.formattedDosage,
                      stat.medication.formattedStock,
                      '${stat.adherencePercent}% (${stat.completedCount}/${stat.expectedCount})',
                    ],
                ],
              ),
              pw.SizedBox(height: 16),

              // 4. 주사·피하수액 4부위 분포
              pw.Text(
                '2. 주사·피하수액 4부위 로테이션 분포',
                style: boldStyle.copyWith(fontSize: 12),
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F8F9FA'),
                  borderRadius: pw.BorderRadius.circular(8),
                  border: pw.Border.all(color: PdfColor.fromHex('#E5E7EB')),
                ),
                child: pw.Row(
                  children: [
                    for (final site in InjectionSite.values)
                      pw.Expanded(
                        child: pw.Column(
                          children: [
                            pw.Text(
                              site.labelKo,
                              style: boldStyle.copyWith(
                                fontSize: 9,
                                color: avoidedSet.contains(site)
                                    ? PdfColor.fromHex('#DC2626')
                                    : PdfColor.fromHex('#111827'),
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              '${summary.injectionSiteCounts[site] ?? 0}회',
                              style: boldStyle.copyWith(fontSize: 13),
                            ),
                            pw.Text(
                              avoidedSet.contains(site)
                                  ? '부음·피하기'
                                  : site == summary.recommendedNextSite
                                      ? '다음 추천'
                                      : '정상',
                              style: baseStyle.copyWith(
                                fontSize: 8,
                                color: avoidedSet.contains(site)
                                    ? PdfColor.fromHex('#DC2626')
                                    : site == summary.recommendedNextSite
                                        ? PdfColor.fromHex('#059669')
                                        : PdfColor.fromHex('#6B7280'),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),

              // 5. 최근 특이사항(증상) 및 핵심 바이탈 기록
              pw.Text(
                '3. 최근 30일 특이사항(증상) 관찰 기록',
                style: boldStyle.copyWith(fontSize: 12),
              ),
              pw.SizedBox(height: 6),
              if (summary.recentNotes.isEmpty)
                pw.Text(
                  '최근 30일간 기록된 특이 증상이 없습니다.',
                  style: baseStyle.copyWith(color: PdfColor.fromHex('#6B7280')),
                )
              else
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    for (final note in summary.recentNotes.take(6))
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 3),
                        child: pw.Text(
                          '• [${note.tag.labelKo}] ${_fmtDate(note.recordedAt)} ${_fmtTime(note.recordedAt)} (${note.loggedByNickname})${note.memo != null && note.memo!.isNotEmpty ? ' — ${note.memo}' : ''}',
                          style: baseStyle,
                        ),
                      ),
                  ],
                ),
              if (summary.recentVitals.isNotEmpty) ...[
                pw.SizedBox(height: 12),
                pw.Text(
                  '4. 최근 핵심 바이탈 (혈당 · 안정 시 호흡수 · 체중)',
                  style: boldStyle.copyWith(fontSize: 12),
                ),
                pw.SizedBox(height: 5),
                pw.Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final vital in summary.recentVitals.take(6))
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(
                          color: vital.isWarningRange
                              ? PdfColor.fromHex('#FEF2F2')
                              : PdfColor.fromHex('#F8F9FA'),
                          borderRadius: pw.BorderRadius.circular(6),
                          border: pw.Border.all(
                            color: vital.isWarningRange
                                ? PdfColor.fromHex('#FECACA')
                                : PdfColor.fromHex('#E5E7EB'),
                          ),
                        ),
                        child: pw.Text(
                          '${vital.type.labelKo} ${vital.formattedValue}${vital.contextTag != null ? ' (${vital.contextTag})' : ''} · ${_fmtDate(vital.recordedAt)}',
                          style: baseStyle.copyWith(
                            fontSize: 8.5,
                            color: vital.isWarningRange
                                ? PdfColor.fromHex('#DC2626')
                                : PdfColor.fromHex('#111827'),
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              pw.Spacer(),
              pw.Divider(color: PdfColor.fromHex('#E5E7EB')),
              pw.SizedBox(height: 4),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'PetDose — 노령 반려동물 투약·수액 트래커',
                    style: baseStyle.copyWith(
                      fontSize: 8,
                      color: PdfColor.fromHex('#9CA3AF'),
                    ),
                  ),
                  pw.Text(
                    '본 리포트는 보호자 기록을 바탕으로 자동 생성되었습니다.',
                    style: baseStyle.copyWith(
                      fontSize: 8,
                      color: PdfColor.fromHex('#9CA3AF'),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  /// 생성한 1페이지 PDF를 OS 공유 시트 / 브라우저 다운로드·인쇄로 내보낸다.
  Future<void> exportAndShare(VetReportSummary summary) async {
    final bytes = await buildOnePageVetPdf(summary);
    final filename =
        'PetDose_${summary.pet.name}_30일_수의사리포트_${_fmtDateCompact(DateTime.now())}.pdf';
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  pw.Widget _kpiBox({
    required String title,
    required String value,
    required String subtitle,
    required PdfColor valueColor,
    required pw.Font boldFont,
    required pw.Font regularFont,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#F8F9FA'),
        borderRadius: pw.BorderRadius.circular(8),
        border: pw.Border.all(color: PdfColor.fromHex('#E5E7EB')),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 8.5,
              color: PdfColor.fromHex('#6B7280'),
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              font: boldFont,
              fontSize: 20,
              color: valueColor,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            subtitle,
            style: pw.TextStyle(
              font: regularFont,
              fontSize: 8,
              color: PdfColor.fromHex('#6B7280'),
            ),
          ),
        ],
      ),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';

  String _fmtDateCompact(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  String _fmtTime(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _fmtPeriod(DateTime start, DateTime end) =>
      '${_fmtDate(start)} ~ ${_fmtDate(end)}';
}
