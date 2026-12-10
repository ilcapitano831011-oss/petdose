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
    test('InjectionSiteService는 직전 부위의 반대쪽을 추천하며 부음/피하기 부위는 자동 제외한다', () {
      const service = InjectionSiteService();

      expect(service.recommendNextSite(null), InjectionSite.leftShoulder);
      expect(
        service.recommendNextSite(InjectionSite.leftShoulder),
        InjectionSite.rightShoulder,
      );
      // 오른쪽 어깨가 부음/피하기 상태이면 자동으로 왼쪽 등으로 건너뛴다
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

    test('DoseService는 같은 날 동일 슬롯의 중복 투약을 방지하고 Undo 시 재고를 복원한다', () {
      final repo = MockPetDoseRepository();
      const inventoryService = InventoryService();
      const injectionSiteService = InjectionSiteService();
      final doseService = DoseService(
        repository: repo,
        inventoryService: inventoryService,
        injectionSiteService: injectionSiteService,
      );

      final first = doseService.completeDose(
        medicationId: 'med_furosemide',
        slot: ScheduleSlot.noon,
        loggedByNickname: '엄마',
      );
      expect(first.isDuplicateBlocked, isFalse);
      expect(first.updatedMedication!.stockRemaining, 1.5);

      final duplicate = doseService.completeDose(
        medicationId: 'med_furosemide',
        slot: ScheduleSlot.noon,
        loggedByNickname: '아빠',
      );
      expect(duplicate.isDuplicateBlocked, isTrue);
      expect(duplicate.existingLog!.loggedByNickname, '엄마');

      final undo = doseService.undoDose(first.log!.id);
      expect(undo!.restoredMedication.stockRemaining, 2.0);
    });
  });

  group('원페이지 UI & 가족 공유 통합 검증', () {
    testWidgets('하단 탭 없는 원페이지에서 원탭 완료 → 3초 Undo → 재고 복원이 동작한다', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _buildTestController();
      await tester.pumpWidget(PetDoseApp(controller: controller));

      // 원페이지 상단과 재고 1줄 경고 노출, 하단 NavigationBar 없음
      expect(find.text('오늘'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.textContaining('재처방/주문 필요'), findsOneWidget);

      // 점심 이뇨제 원탭 완료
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

      // 실행 취소 탭 → 재고 원복
      await tester.tap(find.text('실행 취소'));
      await tester.pumpAndSettle();
      expect(find.textContaining('잔여 2 정'), findsOneWidget);
    });

    testWidgets('원페이지 하단 30일 수의사 요약 카드에서 증상 기록 및 부음/피하기 설정이 동작한다', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _buildTestController();
      await tester.pumpWidget(PetDoseApp(controller: controller));

      // 하단 통합 수의사 요약 카드 노출
      final vetTitle = find.text('30일 수의사 요약');
      await tester.ensureVisible(vetTitle);
      await tester.pumpAndSettle();
      expect(vetTitle, findsOneWidget);
      expect(find.text('PDF 저장/공유'), findsOneWidget);

      // 원탭 증상 태그(구토) 기록
      final vomitingChip = find.byKey(const ValueKey('symptom_tag_vomiting'));
      await tester.ensureVisible(vomitingChip);
      await tester.pumpAndSettle();
      await tester.tap(vomitingChip);
      await tester.pumpAndSettle();
      expect(find.textContaining('특이사항 "구토" 메모가 기록되었어요.'), findsOneWidget);

      // 미니 실루엣 탭 → 주사 부위 상세 시트에서 부음/피하기 토글
      final miniMap = find.byKey(const ValueKey('mini_silhouette_trigger'));
      await tester.ensureVisible(miniMap);
      await tester.pumpAndSettle();
      await tester.tap(miniMap);
      await tester.pumpAndSettle();

      final avoidChip = find.byKey(const ValueKey('detail_avoid_right_shoulder'));
      await tester.ensureVisible(avoidChip);
      await tester.pumpAndSettle();
      await tester.tap(avoidChip);
      await tester.pumpAndSettle();

      expect(
        controller.selectedPetAvoidedSites.contains(InjectionSite.rightShoulder),
        isTrue,
      );
    });

    testWidgets('가족 공유 시트에서 6자리 초대 코드 확인 및 코드 합류가 동작한다', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _buildTestController();
      await tester.pumpWidget(PetDoseApp(controller: controller));

      await tester.tap(find.byKey(const ValueKey('family_share_trigger')));
      await tester.pumpAndSettle();

      expect(find.text('가족 실시간 공유'), findsOneWidget);
      expect(find.text('PD4829'), findsOneWidget);
      expect(find.text('코드 복사'), findsOneWidget);

      // 새 가족 코드로 합류 테스트
      await tester.enterText(find.byType(TextField).at(0), 'AB1234');
      await tester.enterText(find.byType(TextField).at(1), '할머니');
      await tester.tap(find.text('코드로 합류하기'));
      await tester.pumpAndSettle();

      expect(controller.family.inviteCode, 'AB1234');
      expect(controller.currentMember.nickname, '할머니');
    });
  });
}
