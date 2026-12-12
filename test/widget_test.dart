import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:petdose/app.dart';
import 'package:petdose/core/core.dart';
import 'package:petdose/data/data.dart';
import 'package:petdose/event_bus/event_bus_layer.dart';

({
  AppStateController controller,
  InMemoryNotificationGateway notifications,
}) _buildTestHarness({bool startAsPro = false}) {
  final repo = MockPetDoseRepository();
  final notifications = InMemoryNotificationGateway();
  final subscriptionRepo = MockRevenueCatRepository(
    initialStatus: startAsPro
        ? const SubscriptionStatus(
            tier: SubscriptionTier.pro,
            activePlan: SubscriptionPlan.annual,
          )
        : const SubscriptionStatus.free(),
  );

  const inventoryService = InventoryService();
  const injectionSiteService = InjectionSiteService();
  final doseService = DoseService(
    repository: repo,
    inventoryService: inventoryService,
    injectionSiteService: injectionSiteService,
  );
  final reportService = ReportService(
    repository: repo,
    injectionSiteService: injectionSiteService,
  );
  final subscriptionService = SubscriptionService(repository: subscriptionRepo);
  final reminderService = ReminderService(gateway: notifications);
  const pdfReportService = PdfReportService();
  final eventBus = AppEventBus();

  final controller = AppStateController(
    repository: repo,
    doseService: doseService,
    inventoryService: inventoryService,
    injectionSiteService: injectionSiteService,
    reportService: reportService,
    subscriptionService: subscriptionService,
    reminderService: reminderService,
    pdfReportService: pdfReportService,
    eventBus: eventBus,
  );

  return (controller: controller, notifications: notifications);
}

void main() {
  group('Core Layer 비즈니스 로직 검증 (Phase 1~4)', () {
    test('InjectionSiteService는 직전 부위의 반대쪽을 추천하며 부음/피하기 부위는 자동 제외한다', () {
      const service = InjectionSiteService();

      expect(service.recommendNextSite(null), InjectionSite.leftShoulder);
      expect(
        service.recommendNextSite(InjectionSite.leftShoulder),
        InjectionSite.rightShoulder,
      );
      expect(
        service.recommendNextSite(
          InjectionSite.leftShoulder,
          avoidedSites: {InjectionSite.rightShoulder},
        ),
        InjectionSite.leftBack,
      );
    });

    test('InventoryService는 재고 차감/복원 및 3일 치 이하 경고를 정확히 계산한다', () {
      const service = InventoryService();
      const med = Medication(
        id: 'm1',
        petId: 'p1',
        name: '이뇨제',
        type: MedicationType.pill,
        dosageAmount: 0.5,
        dosageUnit: '정',
        stockRemaining: 2.0,
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.noon, timeLabel: '13:00'),
        ],
      );

      expect(service.calculateDaysRemaining(med), 4.0);
      expect(service.isLowStock(med), isFalse);

      final deducted = service.deductStock(med);
      expect(deducted.stockRemaining, 1.5);
      expect(service.isLowStock(deducted), isTrue);

      final restored = service.restoreStock(deducted);
      expect(restored.stockRemaining, 2.0);
      expect(service.isLowStock(restored), isFalse);
    });

    test('DoseService는 중복 투약을 방지하고, 재고 3일 이하 진입 시 로컬 알림이 트리거된다', () async {
      final harness = _buildTestHarness();
      final controller = harness.controller;

      // 오늘 점심 이뇨제 완료 (4일 치 → 3일 치 진입 → LowStockAlertEvent → 로컬 푸시 트리거)
      final first = controller.completeDose(
        medicationId: 'med_furosemide',
        slot: ScheduleSlot.noon,
      );
      expect(first.isDuplicateBlocked, isFalse);
      expect(first.updatedMedication!.stockRemaining, 1.5);

      await Future<void>.delayed(Duration.zero);
      expect(
        harness.notifications.sentAlerts.any((msg) => msg.contains('이뇨제')),
        isTrue,
      );

      // 동일 슬롯 중복 투약 차단
      final duplicate = controller.completeDose(
        medicationId: 'med_furosemide',
        slot: ScheduleSlot.noon,
      );
      expect(duplicate.isDuplicateBlocked, isTrue);

      // 실행 취소 → 재고 복원
      controller.undoDose(first.log!.id);
      expect(
        controller.selectedPetMedications
            .firstWhere((m) => m.id == 'med_furosemide')
            .stockRemaining,
        2.0,
      );
    });

    test('Phase 3: PdfReportService는 유효한 1페이지 수의사 PDF 바이트를 생성한다', () async {
      final harness = _buildTestHarness(startAsPro: true);
      final summary = harness.controller.reportSummary;
      const pdfService = PdfReportService();

      final bytes = await pdfService.buildOnePageVetPdf(
        summary,
        loadGoogleFonts: false,
      );
      expect(bytes.length, greaterThan(500));
      // PDF 시그니처 `%PDF` 확인
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('Phase 4: SubscriptionService는 무료 제한(펫 1마리·약 2개·PDF)과 Pro 무제한을 구분한다',
        () async {
      final repo = MockRevenueCatRepository();
      final service = SubscriptionService(repository: repo);

      expect(service.isPro, isFalse);
      expect(service.checkCanAddPet(1).isAllowed, isFalse);
      expect(service.checkCanAddMedication(2).isAllowed, isFalse);
      expect(service.checkCanExportPdf().isAllowed, isFalse);

      await service.purchasePlan(SubscriptionPlan.annual);
      expect(service.isPro, isTrue);
      expect(service.checkCanAddPet(5).isAllowed, isTrue);
      expect(service.checkCanAddMedication(10).isAllowed, isTrue);
      expect(service.checkCanExportPdf().isAllowed, isTrue);
    });
  });

  group('원페이지 UI · 알림 · 페이월 통합 검증', () {
    testWidgets('원페이지 원탭 완료 → 3초 Undo → 재고 복원이 동작한다', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = _buildTestHarness();
      await tester.pumpWidget(PetDoseApp(controller: harness.controller));

      expect(find.text('오늘'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.textContaining('재처방/주문 필요'), findsOneWidget);

      final furosemideCard = find.byKey(
        const ValueKey('dose_card_med_furosemide_noon'),
      );
      await tester.ensureVisible(furosemideCard);
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(of: furosemideCard, matching: find.text('완료')),
      );
      await tester.pumpAndSettle();

      expect(find.text('실행 취소'), findsOneWidget);
      expect(find.textContaining('잔여 1.5 정'), findsOneWidget);

      await tester.tap(find.text('실행 취소'));
      await tester.pumpAndSettle();
      expect(find.textContaining('잔여 2 정'), findsOneWidget);
    });

    testWidgets('무료 상태에서 PDF 버튼 클릭 시 연간 구독 페이월이 열리고 Pro 전환이 동작한다',
        (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = _buildTestHarness(startAsPro: false);
      await tester.pumpWidget(PetDoseApp(controller: harness.controller));

      // 하단 PDF 버튼 탭 → 무료 플랜이므로 페이월 오픈
      final pdfBtn = find.byKey(const ValueKey('export_pdf_button'));
      await tester.ensureVisible(pdfBtn);
      await tester.pumpAndSettle();
      await tester.tap(pdfBtn);
      await tester.pumpAndSettle();

      expect(find.text('PetDose Pro'), findsOneWidget);
      expect(find.text('연간 프로 구독'), findsOneWidget);

      // 7일 무료 체험 시작 → Pro 활성화 확인
      final purchaseBtn = find.byKey(const ValueKey('purchase_pro_button'));
      await tester.ensureVisible(purchaseBtn);
      await tester.pumpAndSettle();
      await tester.tap(purchaseBtn);
      await tester.pumpAndSettle();

      expect(harness.controller.isPro, isTrue);
      await tester.drag(find.byType(ListView).first, const Offset(0, 500));
      await tester.pumpAndSettle();
      expect(find.text('PRO'), findsOneWidget);
    });

    testWidgets('알림 설정 시트와 가족 공유 시트가 정상 동작한다', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = _buildTestHarness();
      await tester.pumpWidget(PetDoseApp(controller: harness.controller));

      // 알림 설정 시트 오픈
      await tester.tap(find.byKey(const ValueKey('reminder_settings_trigger')));
      await tester.pumpAndSettle();
      expect(find.text('투약 · 재고 부족 알림'), findsOneWidget);
      expect(find.text('테스트 알림 보내기'), findsOneWidget);

      // 시트 닫기 후 가족 공유 시트 오픈
      Navigator.of(tester.element(find.text('투약 · 재고 부족 알림'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('family_share_trigger')));
      await tester.pumpAndSettle();
      expect(find.text('가족 실시간 공유'), findsOneWidget);
      expect(find.text('PD4829'), findsOneWidget);
    });
  });
}
