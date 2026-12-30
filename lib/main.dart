import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/core.dart';
import 'data/data.dart';
import 'event_bus/event_bus_layer.dart';

/// Composition Root: 4계층 단방향 아키텍처(Data → Core → EventBus → View) 의존성 조립.
/// - Phase 1: 원페이지 투약·수액 트래커 + SharedPreferences 로컬 영속 저장소
/// - Phase 2: SUPABASE_URL / SUPABASE_ANON_KEY 주입 시 실시간 가족 동기화 활성화
/// - Phase 3: LocalNotificationGateway(로컬 타임존 + 실제 시간 예약) + PdfReportService 연결
/// - Phase 4: SubscriptionRepository (영속 구독 상태 + RevenueCat 연동 인터페이스) 연결
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {
    prefs = null;
  }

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
      repository = prefs != null
          ? LocalPetDoseRepository(prefs: prefs)
          : MockPetDoseRepository();
    }
  } else {
    repository = prefs != null
        ? LocalPetDoseRepository(prefs: prefs)
        : MockPetDoseRepository();
  }

  final NotificationGateway notificationGateway = LocalNotificationGateway(
    prefs: prefs,
  );
  await notificationGateway.initialize();

  final SubscriptionRepository subscriptionRepository =
      MockRevenueCatRepository(prefs: prefs);

  // 기존 로컬 데이터가 이미 저장되어 있으면 바로 홈 진입, 완전 신규 설치면 30초 온보딩 노출
  final hasExistingLocalData =
      prefs?.containsKey('petdose_local_state_v1') ?? false;
  final AppPreferencesRepository preferencesRepository = prefs != null
      ? SharedPreferencesAppRepository(
          prefs: prefs,
          defaultOnboardingCompleted:
              hasExistingLocalData || AppConfig.isSupabaseConfigured,
        )
      : InMemoryPreferencesRepository(
          initial: const AppPreferences(onboardingCompleted: false),
        );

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
    preferencesRepository: preferencesRepository,
  );

  // 4. View Layer (순수 원페이지 UI)
  runApp(PetDoseApp(controller: controller));
}
