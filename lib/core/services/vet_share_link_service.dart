import 'dart:convert';

import '../../data/models/models.dart';
import '../models/vet_report_summary.dart';

/// [Core Layer] 수의사 진료실 공유용 읽기 전용 요약 텍스트 & QR 페이로드 생성 서비스
class VetShareLinkService {
  const VetShareLinkService();

  /// 수의사에게 카톡/문자로 바로 붙여넣을 수 있는 구조화된 30일 요약 텍스트
  String buildReadableVetText(VetReportSummary summary) {
    final pet = summary.pet;
    final buffer = StringBuffer()
      ..writeln('[PetDose 수의사 제출용 30일 투약 요약]')
      ..writeln(
        '환자: ${pet.name} (${pet.species.labelKo} / ${pet.weightKg.toStringAsFixed(1)}kg)',
      )
      ..writeln(
        '이행률: ${summary.overallAdherencePercent}% (${summary.totalCompletedDoses}/${summary.totalExpectedDoses}회)',
      )
      ..writeln('--- 약품별 현황 ---');

    for (final stat in summary.medicationStats) {
      final rec = stat.medication.recurrenceBadgeKo.isEmpty
          ? ''
          : ' [${stat.medication.recurrenceBadgeKo}]';
      buffer.writeln(
        '• ${stat.medication.name}$rec (${stat.medication.formattedDosage}): ${stat.adherencePercent}% · 잔여 ${stat.medication.formattedStock}',
      );
    }

    if (summary.totalInjectionCount > 0) {
      buffer
        ..writeln('--- 주사·수액 분포 (총 ${summary.totalInjectionCount}회) ---')
        ..writeln(
          InjectionSite.values
              .map((s) => '${s.labelKo} ${summary.injectionSiteCounts[s] ?? 0}회')
              .join(' / '),
        );
      if (pet.avoidedSites.isNotEmpty) {
        buffer.writeln(
          '피하기 표시: ${pet.avoidedSites.map((s) => s.labelKo).join(', ')}',
        );
      }
    }

    if (summary.recentVitals.isNotEmpty) {
      buffer.writeln('--- 최근 바이탈 ---');
      for (final vital in summary.recentVitals.take(4)) {
        buffer.writeln(
          '• ${vital.type.labelKo}: ${vital.formattedValue}${vital.contextTag != null ? ' (${vital.contextTag})' : ''}',
        );
      }
    }

    if (summary.recentNotes.isNotEmpty) {
      buffer.writeln('--- 최근 특이사항 (${summary.recentNotes.length}건) ---');
      for (final note in summary.recentNotes.take(5)) {
        final memoPart =
            (note.memo != null && note.memo!.isNotEmpty) ? ' - ${note.memo}' : '';
        buffer.writeln('• [${note.tag.labelKo}]$memoPart');
      }
    }
    return buffer.toString().trim();
  }

  /// QR 코드 및 웹 링크 공유용 컴팩트 읽기 전용 스냅샷 URL 생성
  String buildReadOnlyShareUrl(VetReportSummary summary) {
    final compact = {
      'v': 2,
      'pet': summary.pet.name,
      'sp': summary.pet.species.value,
      'kg': summary.pet.weightKg,
      'adh': summary.overallAdherencePercent,
      'done': summary.totalCompletedDoses,
      'exp': summary.totalExpectedDoses,
      'meds': [
        for (final s in summary.medicationStats.take(8))
          {
            'n': s.medication.name,
            'd': s.medication.formattedDosage,
            'a': s.adherencePercent,
            'r': s.medication.formattedStock,
          },
      ],
      'inj': summary.totalInjectionCount,
      'notes': summary.recentNotes.length,
    };
    final encoded = base64UrlEncode(utf8.encode(jsonEncode(compact)));
    return 'https://petdose.app/vet-report?d=$encoded';
  }
}
