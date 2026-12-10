import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../event_bus/event_bus_layer.dart';
import '../screens/add_medication_screen.dart';
import '../screens/home_screen.dart';
import '../screens/injection_map_screen.dart';
import '../screens/report_screen.dart';
import '../theme/app_theme.dart';

/// [View Layer] 3개 핵심 탭(오늘 / 주사 맵 / 리포트) 및 EventBus 기반 전역 3초 Undo 스낵바 호스트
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
  int _currentIndex = 0;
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

      case LowStockAlertEvent():
        // 투약 완료 Undo 스낵바를 덮어쓰지 않고, 약품 추가 등으로 재고 부족이 감지된 경우 표시
        // (투약 완료 직후에는 홈 상단 빨간 경고 배너가 즉시 노출됨)
        break;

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

      case ObservationNoteRemovedEvent():
      case PetSwitchedEvent():
      case CurrentMemberSwitchedEvent():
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final screens = [
          HomeScreen(
            controller: widget.controller,
            onOpenAddMedication: _openAddMedication,
          ),
          InjectionMapScreen(
            controller: widget.controller,
            onOpenAddMedication: _openAddMedication,
          ),
          ReportScreen(
            controller: widget.controller,
          ),
        ];

        return Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: screens,
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _currentIndex,
              onDestinationSelected: (index) {
                setState(() => _currentIndex = index);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.check_circle_outline_rounded),
                  selectedIcon: Icon(Icons.check_circle_rounded),
                  label: '오늘',
                ),
                NavigationDestination(
                  icon: Icon(Icons.my_location_outlined),
                  selectedIcon: Icon(Icons.my_location_rounded),
                  label: '주사 맵',
                ),
                NavigationDestination(
                  icon: Icon(Icons.assessment_outlined),
                  selectedIcon: Icon(Icons.assessment_rounded),
                  label: '리포트',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
