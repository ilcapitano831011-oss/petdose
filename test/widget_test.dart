import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:petdose/app.dart';
import 'package:petdose/core/core.dart';
import 'package:petdose/data/data.dart';
import 'package:petdose/event_bus/event_bus_layer.dart';

({
  AppStateController controller,
  InMemoryNotificationGateway notifications,
}) _buildTestHarness({
  bool startAsPro = false,
  bool onboardingCompleted = true,
}) {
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
  final prefsRepo = InMemoryPreferencesRepository(
    initial: AppPreferences(onboardingCompleted: onboardingCompleted),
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
    preferencesRepository: prefsRepo,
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

    test('Phase 3: PdfReportService는 번들 한글 폰트로 오프라인 1페이지 PDF를 생성한다', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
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

    test('Phase 4: SubscriptionService는 리밸런싱된 무료(펫 1마리·약 5개·PDF)와 Pro 무제한을 구분한다',
        () async {
      final repo = MockRevenueCatRepository();
      final service = SubscriptionService(repository: repo);

      expect(service.isPro, isFalse);
      expect(service.checkCanAddPet(1).isAllowed, isFalse);
      expect(service.checkCanAddMedication(4).isAllowed, isTrue);
      expect(service.checkCanAddMedication(5).isAllowed, isFalse);
      expect(service.checkCanExportPdf().isAllowed, isFalse);

      await service.purchasePlan(SubscriptionPlan.annual);
      expect(service.isPro, isTrue);
      expect(service.checkCanAddPet(5).isAllowed, isTrue);
      expect(service.checkCanAddMedication(10).isAllowed, isTrue);
      expect(service.checkCanExportPdf().isAllowed, isTrue);
    });

    test('격일/요일 스케줄, 부분 투여량 차감/복원, 처방전 OCR 파서, 바이탈·QR 요약이 정확히 동작한다', () {
      const inventory = InventoryService();
      final anchor = DateTime(2026, 12, 1);

      // 격일(2일마다) 100ml 수액, 잔여 500ml → 일평균 50ml → 10일 치
      final fluidMed = Medication(
        id: 'med_alt_fluid',
        petId: 'pet_choco',
        name: '격일 피하수액',
        type: MedicationType.fluid,
        dosageAmount: 100.0,
        dosageUnit: 'ml',
        stockRemaining: 500.0,
        scheduleTimes: const [
          ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '20:00'),
        ],
        recurrenceType: RecurrenceType.everyNDays,
        intervalDays: 2,
        startDate: anchor,
      );
      expect(fluidMed.isScheduledOn(DateTime(2026, 12, 1)), isTrue);
      expect(fluidMed.isScheduledOn(DateTime(2026, 12, 2)), isFalse);
      expect(fluidMed.isScheduledOn(DateTime(2026, 12, 3)), isTrue);
      expect(inventory.calculateDaysRemaining(fluidMed), 10.0);

      // 부분 투여량(60ml) 차감 및 실행 취소 복원 검증
      final harness = _buildTestHarness(startAsPro: true);
      final controller = harness.controller;
      final createdFluid = controller.registerMedication(
        name: '격일 수액 테스트',
        type: MedicationType.fluid,
        dosageAmount: 100.0,
        dosageUnit: 'ml',
        stockRemaining: 500.0,
        scheduleTimes: const [
          ScheduleEntry(slot: ScheduleSlot.evening, timeLabel: '20:00'),
        ],
        recurrenceType: RecurrenceType.everyNDays,
        intervalDays: 2,
        startDate: DateTime.now(),
      );
      final partialResult = controller.completeDose(
        medicationId: createdFluid.id,
        slot: ScheduleSlot.evening,
        actualDosage: 60.0,
        memo: '몸부림쳐서 60ml 중단',
      );
      expect(partialResult.updatedMedication!.stockRemaining, 440.0);
      controller.undoDose(partialResult.log!.id);
      expect(
        controller.selectedPetMedications
            .firstWhere((m) => m.id == createdFluid.id)
            .stockRemaining,
        500.0,
      );

      // 처방전 OCR 파서 검증
      const ocrParser = PrescriptionOcrParser();
      final parsedPill =
          ocrParser.parse('베트메딘 1.25mg 1회 0.5정 1일 2회 14일분');
      expect(parsedPill, isNotNull);
      expect(parsedPill!.type, MedicationType.pill);
      expect(parsedPill.dosageAmount, 0.5);
      expect(parsedPill.dosageUnit, '정');
      expect(parsedPill.stockRemaining, 14.0);
      expect(parsedPill.slots.length, 2);

      final parsedFluid = ocrParser.parse('하트만 피하수액 100ml 격일 10회분');
      expect(parsedFluid, isNotNull);
      expect(parsedFluid!.type, MedicationType.fluid);
      expect(parsedFluid.recurrenceType, RecurrenceType.everyNDays);
      expect(parsedFluid.intervalDays, 2);
      expect(parsedFluid.stockRemaining, 1000.0);

      // 바이탈 & 수의사 QR/공유 요약 검증
      final vital = controller.addVitalRecord(
        type: VitalType.respiratoryRate,
        value: 32,
        contextTag: '수면 중',
      );
      expect(vital.isWarningRange, isTrue);
      expect(controller.buildVetShareText(), contains('PetDose 수의사 제출용 30일 투약 요약'));
      expect(controller.buildVetShareUrl(), startsWith('https://petdose.app/vet-report?d='));
    });

    test('UuidV4와 로컬 스냅샷 직렬화/복원, 펫·약품 CRUD 및 재고 리필이 정상 동작한다', () {
      final uuid = UuidV4.generate();
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(uuid),
        isTrue,
      );

      final harness = _buildTestHarness(startAsPro: true);
      final controller = harness.controller;

      // 펫 추가 → 수정 → 삭제
      final addedPet = controller.registerPet(
        name: '보리',
        species: PetSpecies.dog,
        weightKg: 6.2,
      );
      expect(controller.selectedPet.id, addedPet.id);
      expect(controller.pets.length, 3);

      controller.updateSelectedPetProfile(
        name: '보리2',
        species: PetSpecies.cat,
        weightKg: 4.1,
      );
      expect(controller.selectedPet.name, '보리2');
      expect(controller.selectedPet.species, PetSpecies.cat);

      // 약품 등록(커스텀 시간) → 수정 → 리필 → 삭제
      final addedMed = controller.registerMedication(
        name: '신장약',
        type: MedicationType.pill,
        dosageAmount: 1.0,
        dosageUnit: '정',
        stockRemaining: 2.0,
        scheduleTimes: const [
          ScheduleEntry(slot: ScheduleSlot.morning, timeLabel: '07:30'),
        ],
      );
      expect(controller.lowStockAlerts.any((a) => a.medication.id == addedMed.id), isTrue);

      controller.refillMedicationStock(
        medicationId: addedMed.id,
        addedAmount: 10.0,
      );
      expect(controller.lowStockAlerts.any((a) => a.medication.id == addedMed.id), isFalse);

      final updatedMed = controller.updateMedication(
        medicationId: addedMed.id,
        name: '신장약 Pro',
        type: MedicationType.pill,
        dosageAmount: 1.0,
        dosageUnit: '정',
        stockRemaining: 12.0,
        scheduleTimes: const [
          ScheduleEntry(slot: ScheduleSlot.morning, timeLabel: '07:45'),
        ],
      );
      expect(updatedMed.name, '신장약 Pro');
      expect(
        controller.reminderPreviews.any((p) => p.timeLabel == '07:45'),
        isTrue,
      );

      // 닉네임 변경
      controller.updateMyNickname('할머니');
      expect(controller.currentMember.nickname, '할머니');

      // 삭제 검증
      expect(controller.deleteMedication(addedMed.id), isTrue);
      expect(controller.deletePet(addedPet.id), isTrue);
      expect(controller.pets.length, 2);

      // JSON 스냅샷 직렬화 및 복원 검증
      final sourceRepo = MockPetDoseRepository();
      sourceRepo.updateMemberNickname('보호자A');
      final snapshot = sourceRepo.exportSnapshotJson();
      final restoredRepo = MockPetDoseRepository();
      expect(restoredRepo.restoreSnapshotJson(snapshot), isTrue);
      expect(restoredRepo.getCurrentMember().nickname, '보호자A');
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
      await tester.scrollUntilVisible(
        pdfBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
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
      await tester.drag(find.byType(ListView).first, const Offset(0, 900));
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

    testWidgets('재고 경고 배너 원탭 리필, 30일 상세 시트, 반려동물 추가(Pro/무료 게이팅)가 동작한다',
        (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = _buildTestHarness(startAsPro: true);
      await tester.pumpWidget(PetDoseApp(controller: harness.controller));

      // 1. 오늘 진행률 배지 표시 확인
      expect(find.byKey(const ValueKey('today_progress_badge')), findsOneWidget);

      // 2. 저재고 배너에서 '+ 보충' 탭 → +7일 치 리필 → 경고 해소
      final refillTrigger = find.byKey(
        const ValueKey('low_stock_refill_med_insulin'),
      );
      expect(refillTrigger, findsOneWidget);
      await tester.tap(refillTrigger);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('refill_preset_0')));
      await tester.pumpAndSettle();
      expect(
        harness.controller.lowStockAlerts
            .any((a) => a.medication.id == 'med_insulin'),
        isFalse,
      );

      // 3. 30일 수의사 요약 카드 '상세' 버튼 → 약품별 이행률 & 타임라인 시트 확인
      final detailBtn = find.byKey(const ValueKey('vet_detail_button'));
      await tester.scrollUntilVisible(
        detailBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(detailBtn);
      await tester.pumpAndSettle();
      expect(find.text('초코 30일 투약 상세 기록'), findsOneWidget);
      expect(find.text('약품별 30일 이행률 및 잔여 재고'), findsOneWidget);

      Navigator.of(tester.element(find.text('초코 30일 투약 상세 기록'))).pop();
      await tester.pumpAndSettle();

      // 4. 상단으로 스크롤 후 반려동물 드롭다운에서 새 반려동물 추가
      await tester.drag(find.byType(ListView).first, const Offset(0, 900));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('pet_dropdown_trigger')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu_add_pet')));
      await tester.pumpAndSettle();

      expect(find.text('새 반려동물 등록'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('pet_name_field')), '두부');
      await tester.tap(find.byKey(const ValueKey('save_pet_button')));
      await tester.pumpAndSettle();

      expect(harness.controller.selectedPet.name, '두부');
    });

    testWidgets('신규 유저 온보딩 → 내 아이 등록 완료 시 홈 화면으로 진입한다', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = _buildTestHarness(onboardingCompleted: false);
      await tester.pumpWidget(PetDoseApp(controller: harness.controller));

      expect(find.textContaining('30초 만에 시작해요'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('onboarding_pet_name_field')),
        '몽이',
      );
      await tester.tap(find.byKey(const ValueKey('onboarding_next_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('onboarding_skip_med_button')));
      await tester.pumpAndSettle();

      expect(harness.controller.needsOnboarding, isFalse);
      expect(harness.controller.selectedPet.name, '몽이');
      expect(find.text('오늘'), findsOneWidget);
    });

    testWidgets('과거 날짜 탐색, 설정(다크모드/큰 글씨), 바이탈 호흡수 측정, 수의사 QR 공유 시트가 동작한다',
        (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final harness = _buildTestHarness(startAsPro: true);
      await tester.pumpWidget(PetDoseApp(controller: harness.controller));

      // 1. 어제로 날짜 이동 → '어제' 타이틀 노출
      await tester.tap(find.byKey(const ValueKey('prev_day_button')));
      await tester.pumpAndSettle();
      expect(find.text('어제'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('next_day_button')));
      await tester.pumpAndSettle();
      expect(find.text('오늘'), findsOneWidget);

      // 2. 설정 시트 → 다크모드 & 시니어 큰 글씨 전환
      await tester.tap(find.byKey(const ValueKey('settings_trigger')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('theme_mode_dark')));
      await tester.pumpAndSettle();
      expect(harness.controller.themePreference, AppThemePreference.dark);

      Navigator.of(tester.element(find.text('화면 · 접근성 · 계정 설정'))).pop();
      await tester.pumpAndSettle();

      // 3. 수의사 QR 공유 시트 오픈
      final qrBtn = find.byKey(const ValueKey('vet_qr_share_button'));
      await tester.scrollUntilVisible(
        qrBtn,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(qrBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('수의사 공유 (QR · 링크 · PDF)'), findsOneWidget);
    });
  });
}
