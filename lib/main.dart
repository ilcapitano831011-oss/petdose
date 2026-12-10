import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/core.dart';
import 'data/data.dart';
import 'event_bus/event_bus_layer.dart';

/// Composition Root: 4계층 단방향 아키텍처(Data → Core → EventBus → View) 의존성 조립.
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`가 설정되면
/// Supabase 실시간 가족 동기화 모드로 자동 전환되고, 미설정 시 Mock 체험 모드로 실행된다.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Data Layer (Supabase Realtime 또는 Mock 저장소)
  PetDoseRepository repository;
  if (AppConfig.isSupabaseConfigured) {
    try {
      await Supabase.initialize(
        url: AppConfig.supabaseUrl,
        publishableKey: AppConfig.supabaseAnonKey,
      );
      final supabaseRepo = SupabasePetDoseRepository(Supabase.instance.client);
      await supabaseRepo.initialize();
      repository = supabaseRepo;
    } catch (_) {
      repository = MockPetDoseRepository();
    }
  } else {
    repository = MockPetDoseRepository();
  }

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

  // 4. View Layer (순수 UI — 원페이지)
  runApp(PetDoseApp(controller: controller));
}
