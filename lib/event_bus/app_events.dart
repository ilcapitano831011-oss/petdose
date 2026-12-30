import '../core/core.dart';
import '../data/data.dart';

/// [EventBus Layer] 앱 전역 상태 변화 도메인 이벤트 기반 클래스
sealed class AppEvent {
  AppEvent({DateTime? occurredAt}) : occurredAt = occurredAt ?? DateTime.now();

  final DateTime occurredAt;
}

/// 투약 완료 이벤트 (원탭 완료 또는 가족 실시간 동기화 수신)
class DoseCompletedEvent extends AppEvent {
  DoseCompletedEvent({
    required this.log,
    required this.medication,
    this.isRemoteFamilySync = false,
    super.occurredAt,
  });

  final DoseLog log;
  final Medication medication;
  final bool isRemoteFamilySync;
}

/// 3초 실행 취소(Undo) 완료 이벤트
class DoseUndoneEvent extends AppEvent {
  DoseUndoneEvent({
    required this.removedLog,
    required this.restoredMedication,
    super.occurredAt,
  });

  final DoseLog removedLog;
  final Medication restoredMedication;
}

/// 중복 투약 방지 차단 이벤트
class DuplicateDoseBlockedEvent extends AppEvent {
  DuplicateDoseBlockedEvent({
    required this.medication,
    required this.existingLog,
    super.occurredAt,
  });

  final Medication medication;
  final DoseLog existingLog;
}

/// 재고 3일 치 이하 경고 이벤트 (Phase 3 로컬 알림 트리거와도 연결됨)
class LowStockAlertEvent extends AppEvent {
  LowStockAlertEvent({
    required this.alert,
    super.occurredAt,
  });

  final StockAlert alert;
}

/// 새 약품 등록 이벤트
class MedicationAddedEvent extends AppEvent {
  MedicationAddedEvent({
    required this.medication,
    super.occurredAt,
  });

  final Medication medication;
}

/// 특이사항(증상) 원탭 메모 기록 이벤트
class ObservationNoteAddedEvent extends AppEvent {
  ObservationNoteAddedEvent({
    required this.note,
    super.occurredAt,
  });

  final ObservationNote note;
}

/// 특이사항 메모 삭제 이벤트
class ObservationNoteRemovedEvent extends AppEvent {
  ObservationNoteRemovedEvent({
    required this.note,
    super.occurredAt,
  });

  final ObservationNote note;
}

/// 선택 반려동물 전환 이벤트
class PetSwitchedEvent extends AppEvent {
  PetSwitchedEvent({
    required this.pet,
    super.occurredAt,
  });

  final Pet pet;
}

/// 현재 기록자(가족 구성원) 전환 이벤트
class CurrentMemberSwitchedEvent extends AppEvent {
  CurrentMemberSwitchedEvent({
    required this.member,
    super.occurredAt,
  });

  final FamilyMember member;
}

/// 주사 부위 '부음/피하기' 토글 이벤트
class AvoidedSiteToggledEvent extends AppEvent {
  AvoidedSiteToggledEvent({
    required this.pet,
    required this.site,
    required this.isAvoided,
    super.occurredAt,
  });

  final Pet pet;
  final InjectionSite site;
  final bool isAvoided;
}

/// 6자리 가족 초대 코드 생성 또는 합류 완료 이벤트
class FamilyJoinedEvent extends AppEvent {
  FamilyJoinedEvent({
    required this.family,
    required this.member,
    required this.isNewFamily,
    super.occurredAt,
  });

  final Family family;
  final FamilyMember member;
  final bool isNewFamily;
}

/// Supabase Realtime을 통해 다른 가족 기기의 변경사항이 도착했을 때 발생
class FamilyRemoteSyncEvent extends AppEvent {
  FamilyRemoteSyncEvent({
    this.summaryMessage,
    super.occurredAt,
  });

  final String? summaryMessage;
}

/// 구독 상태(무료 ↔ Pro) 변경 이벤트
class SubscriptionChangedEvent extends AppEvent {
  SubscriptionChangedEvent({
    required this.status,
    super.occurredAt,
  });

  final SubscriptionStatus status;
}

/// 로컬 알림 ON/OFF 또는 예약 목록 갱신 이벤트
class RemindersUpdatedEvent extends AppEvent {
  RemindersUpdatedEvent({
    required this.isEnabled,
    required this.scheduledCount,
    super.occurredAt,
  });

  final bool isEnabled;
  final int scheduledCount;
}

/// 수의사 제출용 1페이지 PDF 내보내기 완료 이벤트
class PdfExportedEvent extends AppEvent {
  PdfExportedEvent({
    required this.petName,
    super.occurredAt,
  });

  final String petName;
}

/// 반려동물 추가 이벤트
class PetAddedEvent extends AppEvent {
  PetAddedEvent({
    required this.pet,
    super.occurredAt,
  });

  final Pet pet;
}

/// 반려동물 정보 수정 이벤트
class PetUpdatedEvent extends AppEvent {
  PetUpdatedEvent({
    required this.pet,
    super.occurredAt,
  });

  final Pet pet;
}

/// 반려동물 삭제 이벤트
class PetDeletedEvent extends AppEvent {
  PetDeletedEvent({
    required this.pet,
    super.occurredAt,
  });

  final Pet pet;
}

/// 기존 약품 수정 이벤트
class MedicationUpdatedEvent extends AppEvent {
  MedicationUpdatedEvent({
    required this.medication,
    super.occurredAt,
  });

  final Medication medication;
}

/// 약품 삭제 이벤트
class MedicationDeletedEvent extends AppEvent {
  MedicationDeletedEvent({
    required this.medication,
    super.occurredAt,
  });

  final Medication medication;
}

/// 약품 재고 보충(리필) 이벤트
class MedicationRefilledEvent extends AppEvent {
  MedicationRefilledEvent({
    required this.medication,
    required this.addedAmount,
    super.occurredAt,
  });

  final Medication medication;
  final double addedAmount;
}

/// 현재 사용자 호칭(닉네임) 변경 이벤트
class MemberNicknameUpdatedEvent extends AppEvent {
  MemberNicknameUpdatedEvent({
    required this.member,
    super.occurredAt,
  });

  final FamilyMember member;
}

/// 조회 날짜 변경 이벤트 (어제/오늘/지난 날짜 탐색)
class DateChangedEvent extends AppEvent {
  DateChangedEvent({
    required this.selectedDate,
    super.occurredAt,
  });

  final DateTime selectedDate;
}

/// 바이탈(혈당/호흡수/체중) 기록 추가 이벤트
class VitalRecordAddedEvent extends AppEvent {
  VitalRecordAddedEvent({
    required this.record,
    super.occurredAt,
  });

  final VitalRecord record;
}

/// 바이탈 기록 삭제 이벤트
class VitalRecordRemovedEvent extends AppEvent {
  VitalRecordRemovedEvent({
    required this.record,
    super.occurredAt,
  });

  final VitalRecord record;
}

/// 앱 환경 설정(다크모드/큰 글씨/바이탈 표시/온보딩) 변경 이벤트
class PreferencesUpdatedEvent extends AppEvent {
  PreferencesUpdatedEvent({
    required this.preferences,
    super.occurredAt,
  });

  final AppPreferences preferences;
}

/// 소셜 계정 연동 완료 이벤트
class SocialAccountLinkedEvent extends AppEvent {
  SocialAccountLinkedEvent({
    required this.provider,
    super.occurredAt,
  });

  final SocialAuthProvider provider;
}
