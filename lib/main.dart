import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/core.dart';
import 'data/data.dart';
import 'event_bus/event_bus_layer.dart';

/// Composition Root: 4계층 단방향 아키텍처(Data → Core → EventBus → View) 의존성 조립
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Data Layer (Phase 1: Mock 저장소 / Phase 2: Supabase 저장소로 교체)
  final PetDoseRepository repository = MockPetDoseRepository();

  // 2. Core Layer (순수 비즈니스 로직)
  const inventoryService = InventoryService();
  const injectionSiteService = InjectionSiteService();
  final doseService = DoseService(
    repository: repository,
    inventoryService: inventoryService,
    injectionSiteService: injectionSiteService,
  );
  final reportService = ReportService(
    repository: repository,
    injectionSiteService: injectionSiteService,
  );

  // 3. EventBus Layer (상태 변화 이벤트 전파 및 단방향 브릿지)
  final eventBus = AppEventBus();
  final controller = AppStateController(
    repository: repository,
    doseService: doseService,
    inventoryService: inventoryService,
    injectionSiteService: injectionSiteService,
    reportService: reportService,
    eventBus: eventBus,
  );

  // 4. View Layer (순수 UI)
  runApp(PetDoseApp(controller: controller));
}
