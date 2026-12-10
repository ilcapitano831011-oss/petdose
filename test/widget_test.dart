import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petdose/app.dart';
import 'package:petdose/core/core.dart';
import 'package:petdose/data/data.dart';
import 'package:petdose/event_bus/event_bus_layer.dart';

AppStateController _buildTestController() {
  final repo = MockPetDoseRepository();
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
  final eventBus = AppEventBus();

  return AppStateController(
    repository: repo,
    doseService: doseService,
    inventoryService: inventoryService,
    injectionSiteService: injectionSiteService,
    reportService: reportService,
    eventBus: eventBus,
  );
}

void main() {
  group('Core Layer 비즈니스 로직 검증', () {
    test('InjectionSiteService는 직전 부위의 반대쪽을 자동 추천한다', () {
      const service = InjectionSiteService();

      expect(service.recommendNextSite(null), InjectionSite.leftShoulder);
      expect(
        service.recommendNextSite(InjectionSite.leftShoulder),
        InjectionSite.rightShoulder,
      );
      expect(
        service.recommendNextSite(InjectionSite.rightShoulder),
        InjectionSite.leftBack,
      );
      expect(
        service.recommendNextSite(InjectionSite.leftBack),
        InjectionSite.rightBack,
      );
      expect(
        service.recommendNextSite(InjectionSite.rightBack),
        InjectionSite.leftShoulder,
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
        stockRemaining: 2.0, // 하루 1회 0.5정 → 4일 치
        scheduleTimes: [
          ScheduleEntry(slot: ScheduleSlot.noon, timeLabel: '13:00'),
        ],
      );

      expect(service.calculateDaysRemaining(med), 4.0);
      expect(service.isLowStock(med), isFalse);

      final deducted = service.deductStock(med);
      expect(deducted.stockRemaining, 1.5);
      expect(service.calculateDaysRemaining(deducted), 3.0);
      expect(service.isLowStock(deducted), isTrue);

      final restored = service.restoreStock(deducted);
      expect(restored.stockRemaining, 2.0);
      expect(service.isLowStock(restored), isFalse);
    });

    test('DoseService는 같은 날 동일 슬롯의 중복 투약을 방지하고 Undo 시 재고를 복원한다', () {
      final repo = MockPetDoseRepository();
      const inventoryService = InventoryService();
      const injectionSiteService = InjectionSiteService();
      final doseService = DoseService(
        repository: repo,
        inventoryService: inventoryService,
        injectionSiteService: injectionSiteService,
      );

      // 오늘 점심 이뇨제 완료
      final first = doseService.completeDose(
        medicationId: 'med_furosemide',
        slot: ScheduleSlot.noon,
        loggedByNickname: '엄마',
      );
      expect(first.isDuplicateBlocked, isFalse);
      expect(first.updatedMedication!.stockRemaining, 1.5);
      expect(first.triggeredLowStockAlert, isTrue);

      // 같은 날 점심 이뇨제 중복 투약 시도 → 차단
      final duplicate = doseService.completeDose(
        medicationId: 'med_furosemide',
        slot: ScheduleSlot.noon,
        loggedByNickname: '아빠',
      );
      expect(duplicate.isDuplicateBlocked, isTrue);
      expect(duplicate.existingLog!.loggedByNickname, '엄마');

      // 실행 취소(Undo) → 로그 삭제 및 재고 원복
      final undo = doseService.undoDose(first.log!.id);
      expect(undo, isNotNull);
      expect(undo!.restoredMedication.stockRemaining, 2.0);
    });
  });

  group('Phase 1 UI & EventBus 통합 검증', () {
    testWidgets('홈 화면 원탭 완료 → 3초 실행 취소(Undo) → 재고 복원 흐름', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _buildTestController();
      await tester.pumpWidget(PetDoseApp(controller: controller));

      // 앱 실행 즉시 오늘의 투약과 3일 이하 재고 경고 배지가 노출된다
      expect(find.text('초코의 오늘 투약'), findsOneWidget);
      expect(find.text('재처방/주문 필요'), findsOneWidget);

      // 점심 이뇨제 카드를 화면 중앙으로 스크롤 후 원탭 완료
      final furosemideCard = find.byKey(
        const ValueKey('dose_card_med_furosemide_noon'),
      );
      await tester.ensureVisible(furosemideCard);
      await tester.pumpAndSettle();
      expect(furosemideCard, findsOneWidget);

      final completeBtn = find.descendant(
        of: furosemideCard,
        matching: find.text('완료'),
      );
      await tester.tap(completeBtn);
      await tester.pumpAndSettle();

      // 완료 후 실행 취소 스낵바 노출 및 재고 차감(2정 → 1.5정) 확인
      expect(find.text('실행 취소'), findsOneWidget);
      expect(find.textContaining('잔여 1.5 정'), findsOneWidget);

      // 실행 취소 탭 → 재고 원복(2 정) 확인
      await tester.tap(find.text('실행 취소'));
      await tester.pumpAndSettle();

      expect(find.textContaining('잔여 2 정'), findsOneWidget);
    });

    testWidgets('주사 맵 탭과 수의사 리포트 탭 전환 및 원탭 증상 태그 기록', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _buildTestController();
      await tester.pumpWidget(PetDoseApp(controller: controller));

      // 주사 맵 탭으로 이동
      await tester.tap(find.text('주사 맵'));
      await tester.pumpAndSettle();
      expect(find.text('주사·수액 부위 맵'), findsOneWidget);
      expect(find.textContaining('다음 추천 부위:'), findsOneWidget);

      // 리포트 탭으로 이동
      await tester.tap(find.text('리포트'));
      await tester.pumpAndSettle();
      expect(find.text('수의사 리포트'), findsOneWidget);
      expect(find.text('PDF 저장/공유'), findsOneWidget);
      expect(find.text('최근 30일 투약 이행률'), findsOneWidget);

      // 원탭 증상 태그(구토) 기록 확인
      final vomitingChip = find.byKey(const ValueKey('symptom_tag_vomiting'));
      await tester.ensureVisible(vomitingChip);
      await tester.pumpAndSettle();
      await tester.tap(vomitingChip);
      await tester.pumpAndSettle();

      expect(find.textContaining('특이사항 "구토" 메모가 기록되었어요.'), findsOneWidget);
    });

    testWidgets('약품 등록 화면에서 새 약품을 추가하면 홈 화면에 즉시 반영된다', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _buildTestController();
      await tester.pumpWidget(PetDoseApp(controller: controller));

      await tester.tap(find.text('약품 추가'));
      await tester.pumpAndSettle();
      expect(find.text('초코 약품 등록'), findsOneWidget);

      // 약품명 입력 후 저장
      await tester.enterText(find.byType(TextFormField).first, '오메가3 보조제');
      final submitBtn = find.text('약품 등록 완료');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // 홈으로 돌아와 새 약품이 표시된다
      expect(find.text('오메가3 보조제'), findsWidgets);
    });
  });
}
