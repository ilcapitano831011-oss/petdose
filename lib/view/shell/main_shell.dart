import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import '../../event_bus/event_bus_layer.dart';
import '../screens/add_medication_screen.dart';
import '../screens/home_screen.dart';
import '../screens/onboarding_screen.dart';
import '../theme/app_theme.dart';

/// [View Layer] 하단 탭 없는 원페이지(One-Page) 루트 셸 및 EventBus 전역 스낵바 호스트
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.controller,
  });

  final AppStateController controller;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late final StreamSubscription<AppEvent> _eventSubscription;

  @override
  void initState() {
    super.initState();
    _eventSubscription =
        widget.controller.eventBus.stream.listen(_handleAppEvent);
  }

  @override
  void dispose() {
    _eventSubscription.cancel();
    super.dispose();
  }

  void _handleAppEvent(AppEvent event) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);

    switch (event) {
      case DoseCompletedEvent():
        final siteText = event.log.injectionSite != null
            ? ' (${event.log.injectionSite!.labelKo})'
            : '';
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              content: Text(
                '${event.medication.name}$siteText 완료 · ${event.log.loggedByNickname}',
              ),
              action: SnackBarAction(
                label: '실행 취소',
                onPressed: () {
                  widget.controller.undoDose(event.log.id);
                },
              ),
            ),
          );

      case DoseUndoneEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(
                '${event.restoredMedication.name} 기록을 취소하고 재고를 복원했어요.',
              ),
            ),
          );

      case DuplicateDoseBlockedEvent():
        final time = UiDateFormatter.formatTime(event.existingLog.administeredAt);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              backgroundColor: AppColors.coralDark,
              content: Text(
                '중복 투약 방지: ${event.existingLog.loggedByNickname}님이 $time에 이미 완료했어요.',
              ),
            ),
          );

      case MedicationAddedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('${event.medication.name}이(가) 등록되었어요.'),
            ),
          );

      case ObservationNoteAddedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              content: Text(
                '특이사항 "${event.note.tag.labelKo}" 메모가 기록되었어요.',
              ),
              action: SnackBarAction(
                label: '실행 취소',
                onPressed: () {
                  widget.controller.removeObservationNote(event.note.id);
                },
              ),
            ),
          );

      case AvoidedSiteToggledEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(
                event.isAvoided
                    ? '${event.site.labelKo} 부위를 피하기로 표시했어요. 다음 추천에서 제외돼요.'
                    : '${event.site.labelKo} 피하기 표시를 해제했어요.',
              ),
            ),
          );

      case FamilyJoinedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              content: Text(
                event.isNewFamily
                    ? '새 가족 초대 코드(${event.family.inviteCode})가 발급되었어요.'
                    : '가족 그룹(${event.family.inviteCode})에 "${event.member.nickname}"(으)로 합류했어요.',
              ),
            ),
          );

      case SubscriptionChangedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              backgroundColor: event.status.isPro
                  ? AppColors.emeraldDark
                  : AppColors.textPrimary,
              content: Text(
                event.status.isPro
                    ? 'PetDose Pro가 활성화되었어요! 이제 PDF와 무제한 기능을 쓸 수 있어요.'
                    : '무료 플랜으로 전환되었어요.',
              ),
            ),
          );

      case PdfExportedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('${event.petName}의 1페이지 수의사 PDF 리포트를 내보냈어요.'),
            ),
          );

      case PetAddedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('${event.pet.name} 프로필이 등록되었어요.'),
            ),
          );

      case PetUpdatedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('${event.pet.name} 프로필이 수정되었어요.'),
            ),
          );

      case PetDeletedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('${event.pet.name} 프로필이 삭제되었어요.'),
            ),
          );

      case MedicationUpdatedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('${event.medication.name} 정보가 수정되었어요.'),
            ),
          );

      case MedicationDeletedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('${event.medication.name}이(가) 삭제되었어요.'),
            ),
          );

      case MedicationRefilledEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              backgroundColor: AppColors.emeraldDark,
              content: Text(
                '${event.medication.name} 재고가 보충되었어요 (잔여 ${event.medication.formattedStock}).',
              ),
            ),
          );

      case MemberNicknameUpdatedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text('내 호칭이 "${event.member.nickname}"(으)로 변경되었어요.'),
            ),
          );

      case VitalRecordAddedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(
                '${event.record.type.labelKo} ${event.record.formattedValue} 기록이 저장되었어요.',
              ),
            ),
          );

      case SocialAccountLinkedEvent():
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              backgroundColor: AppColors.emeraldDark,
              content: Text('${event.provider.labelKo} 계정 백업이 연동되었어요.'),
            ),
          );

      case FamilyRemoteSyncEvent():
        if (event.summaryMessage != null) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                duration: const Duration(seconds: 3),
                backgroundColor: AppColors.emeraldDark,
                content: Text(event.summaryMessage!),
              ),
            );
        }

      case LowStockAlertEvent():
      case ObservationNoteRemovedEvent():
      case PetSwitchedEvent():
      case CurrentMemberSwitchedEvent():
      case RemindersUpdatedEvent():
      case DateChangedEvent():
      case VitalRecordRemovedEvent():
      case PreferencesUpdatedEvent():
        break;
    }
  }

  void _openAddMedication() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddMedicationScreen(controller: widget.controller),
      ),
    );
  }

  void _openEditMedication(Medication medication) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddMedicationScreen(
          controller: widget.controller,
          existingMedication: medication,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (widget.controller.needsOnboarding) {
          return OnboardingScreen(controller: widget.controller);
        }
        return HomeScreen(
          controller: widget.controller,
          onOpenAddMedication: _openAddMedication,
          onOpenEditMedication: _openEditMedication,
        );
      },
    );
  }
}
