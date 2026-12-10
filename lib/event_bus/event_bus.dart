import 'dart:async';

import 'app_events.dart';

/// [EventBus Layer] 단방향 상태 변화 전파용 경량 타입-세이프 EventBus.
/// Core → EventBus → View(및 추후 Phase 2/3 동기화·알림 리스너) 흐름을 유지한다.
class AppEventBus {
  final StreamController<AppEvent> _controller =
      StreamController<AppEvent>.broadcast();

  Stream<AppEvent> get stream => _controller.stream;

  /// 특정 타입의 이벤트만 구독
  Stream<T> on<T extends AppEvent>() {
    return _controller.stream.where((event) => event is T).cast<T>();
  }

  /// 도메인 이벤트 발행
  void publish(AppEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  void dispose() {
    _controller.close();
  }
}
