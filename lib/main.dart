import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/core.dart';
import 'data/data.dart';
import 'event_bus/event_bus_layer.dart';

/// Composition Root: 4계층 단방향 아키텍처(Data → Core → EventBus → View) 의존성 조립.
/// - Phase 2: SUPABASE_URL / SUPABASE_ANON_KEY 주입 시 실시간 가족 동기화 활성화
/// - Phase 3: LocalNotificationGateway + PdfReportService 연결
/// - Phase 4: SubscriptionRepository (RevenueCat 연동 인터페이스) 연결
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Data Layer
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

  final NotificationGateway notificationGateway = LocalNotificationGateway();
  await notificationGateway.initialize();

  final SubscriptionRepository subscriptionRepository =
      MockRevenueCatRepository();

  // 2. Core Layer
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
  final subscriptionService = SubscriptionService(
    repository: subscriptionRepository,
  );
  final reminderService = ReminderService(gateway: notificationGateway);
  const pdfReportService = PdfReportService();

  // 3. EventBus Layer
  final eventBus = AppEventBus();
  final controller = AppStateController(
    repository: repository,
    doseService: doseService,
    inventoryService: inventoryService,
    injectionSiteService: injectionSiteService,
    reportService: reportService,
    subscriptionService: subscriptionService,
    reminderService: reminderService,
    pdfReportService: pdfReportService,
    eventBus: eventBus,
  );

  // 4. View Layer (순수 원페이지 UI)
  runApp(PetDoseApp(controller: controller));
}
