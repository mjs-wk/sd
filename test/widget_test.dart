import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'package:scooter_dispatch/app/app.dart';
import 'package:scooter_dispatch/core/models/dispatch_models.dart';
import 'package:scooter_dispatch/core/models/officer.dart';
import 'package:scooter_dispatch/core/models/patrol_area.dart';
import 'package:scooter_dispatch/core/models/scooter.dart';
import 'package:scooter_dispatch/core/services/app_state.dart';
import 'package:scooter_dispatch/core/services/dispatch_engine.dart';

void main() {
  group('DispatchEngine core business rules', () {
    test('54-scooter E/宏/GO/華 seed & 4 own-scooter officers produce 46 assignments with 0 violations', () {
      final state = AppState(enablePersistence: false);
      expect(state.scooters.length, 54);
      expect(
        state.scooters.where((s) => s.modelType == ScooterModelType.modelE).length,
        13,
      );
      expect(
        state.scooters.where((s) => s.modelType == ScooterModelType.modelHong).length,
        10,
      );
      expect(
        state.scooters.where((s) => s.modelType == ScooterModelType.modelGo).length,
        18,
      );
      expect(
        state.scooters.where((s) => s.modelType == ScooterModelType.modelHua).length,
        13,
      );
      expect(state.ruleConfig.companyAddress, '南西場');
      expect(state.officers.length, 50);
      expect(state.ownScooterOfficerCount, 4);
      expect(state.areas.length, 50);
      expect(state.areas.first.routeCount, 8);
      expect(
        state.areas.any((a) => a.code == 'A20' && a.matchesQuery('峨眉街')),
        isTrue,
      );
      expect(
        PatrolArea.parseRoutes('漢中街、成都路, 昆明街\n峨眉街'),
        ['漢中街', '成都路', '昆明街', '峨眉街'],
      );
      expect(state.assignments.length, 46);
      expect(state.standbyScooters.length, 8);
      expect(state.warningAssignmentCount, 0);
      expect(state.availableHistoryMonths.length, greaterThanOrEqualTo(2));
      expect(state.historyRecords.length, greaterThanOrEqualTo(200));

      for (final a in state.assignments) {
        final scooter = state.scooterById(a.scooterId)!;
        final area = state.areaById(a.areaId)!;
        final officer = state.officerById(a.officerId)!;
        expect(officer.usesOwnScooter, isFalse);
        if (scooter.modelType.isSwapRestricted &&
            scooter.batteryBars <= state.ruleConfig.restrictedLowBatteryThreshold) {
          expect(
            area.distanceFromCompanyKm,
            lessThanOrEqualTo(state.ruleConfig.restrictedLowBatteryMaxDistanceKm),
          );
        }
      }
    });

    test('Pairs low-mileage scooter with high-mileage officer+area for 1600km balancing', () {
      const nearShortArea = PatrolArea(
        id: 'a1',
        code: 'A01',
        name: '和平西路二段',
        district: '古亭區',
        distanceFromCompanyKm: 0.5,
        basePatrolKm: 20,
      );
      const farLongArea = PatrolArea(
        id: 'a2',
        code: 'A50',
        name: '敦煌路西段',
        district: '大同區',
        distanceFromCompanyKm: 8.5,
        basePatrolKm: 45,
      );

      const lowRider = Officer(
        id: 'o1',
        employeeNo: 'OP-01',
        name: '省里程員',
        mileageFactor: 0.8,
        defaultAreaId: 'a1',
      );
      const highRider = Officer(
        id: 'o2',
        employeeNo: 'OP-02',
        name: '高里程員',
        mileageFactor: 1.25,
        defaultAreaId: 'a2',
      );

      const lowKmScooter = Scooter(
        id: 's_low',
        plateNumber: 'EMA-1001',
        modelType: ScooterModelType.modelE,
        batteryBars: 5,
        monthlyMileageKm: 500,
        totalOdometerKm: 5000,
      );
      const highKmScooter = Scooter(
        id: 's_high',
        plateNumber: 'EMA-1002',
        modelType: ScooterModelType.modelE,
        batteryBars: 5,
        monthlyMileageKm: 1300,
        totalOdometerKm: 9000,
      );

      final result = DispatchEngine.optimize(
        slots: [
          DispatchSlot(
            officer: lowRider,
            area: nearShortArea,
            estimatedDailyKm: lowRider.estimateDailyKm(nearShortArea),
          ),
          DispatchSlot(
            officer: highRider,
            area: farLongArea,
            estimatedDailyKm: highRider.estimateDailyKm(farLongArea),
          ),
        ],
        availableScooters: [lowKmScooter, highKmScooter],
        config: const DispatchRuleConfig(),
      );

      final byOfficer = {for (final a in result.assignments) a.officerId: a.scooterId};
      expect(byOfficer['o2'], 's_low');
      expect(byOfficer['o1'], 's_high');
    });

    test('Locked assignment blocks both manual swap and auto-dispatch reassignment', () {
      final state = AppState(enablePersistence: false);
      final first = state.assignments[0];
      final second = state.assignments[1];
      final standby = state.standbyScooters.first;

      // Lock first assignment
      state.toggleLockAssignment(first.officerId);
      expect(state.isScooterLocked(first.scooterId), isTrue);

      // Blocked: assigning a standby scooter to locked officer
      expect(state.manualAssignScooter(first.officerId, standby.id), isFalse);
      // Blocked: swapping another officer into locked officer's scooter
      expect(state.manualAssignScooter(second.officerId, first.scooterId), isFalse);

      // Auto-dispatch preserves locked pair
      state.runAutoDispatch(keepLocks: true);
      final afterAuto =
          state.assignments.firstWhere((a) => a.officerId == first.officerId);
      expect(afterAuto.scooterId, first.scooterId);
      expect(afterAuto.isLocked, isTrue);

      // Unlocking restores manual swap
      state.toggleLockAssignment(first.officerId);
      expect(state.isScooterLocked(first.scooterId), isFalse);
      expect(state.manualAssignScooter(first.officerId, standby.id), isTrue);
      final afterSwap =
          state.assignments.firstWhere((a) => a.officerId == first.officerId);
      expect(afterSwap.scooterId, standby.id);
    });
  });

  testWidgets('Full prototype renders all 4 tabs cleanly on mobile', (WidgetTester tester) async {
    await tester.pumpWidget(const ScooterDispatchApp());

    expect(find.text('一鍵智慧配車'), findsOneWidget);
    expect(find.text('收班錄里程電量'), findsOneWidget);

    await tester.tap(find.text('區域排班'));
    await tester.pumpAndSettle();
    expect(find.text('多週 7 天排班'), findsOneWidget);

    await tester.tap(find.text('機車管理'));
    await tester.pumpAndSettle();
    expect(find.text('新增機車'), findsOneWidget);

    await tester.tap(find.text('人員管理'));
    await tester.pumpAndSettle();
    expect(find.text('新增人員'), findsOneWidget);

    await tester.tap(find.text('歷史查詢'));
    await tester.pumpAndSettle();
    expect(find.text('每日配車與收班明細'), findsOneWidget);
  });

  testWidgets('Desktop console layout renders sidebar and tables cleanly', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ScooterDispatchApp());

    expect(find.textContaining('電腦排班控制台'), findsOneWidget);
    expect(find.text('試算表同步設定'), findsOneWidget);
    expect(find.text('配車方塊牆'), findsOneWidget);
    expect(find.text('安全分區看板'), findsOneWidget);
    expect(find.text('08:30 領車大字板'), findsOneWidget);
    expect(find.textContaining('今日備用輪休車'), findsOneWidget);

    await tester.tap(find.text('安全分區看板'));
    await tester.pumpAndSettle();
    expect(find.textContaining('近距安全區'), findsOneWidget);

    await tester.tap(find.text('08:30 領車大字板'));
    await tester.pumpAndSettle();
    expect(find.textContaining('發鑰匙進度'), findsOneWidget);

    await tester.tap(find.text('LINE 公告'));
    await tester.pumpAndSettle();
    expect(find.text('LINE 群組配車公告'), findsOneWidget);
    await tester.tap(find.text('關閉'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('多週區域排班'));
    await tester.pumpAndSettle();
    expect(find.text('多週 7 天矩陣排班表'), findsOneWidget);
    await tester.tap(find.textContaining('區域路段庫'));
    await tester.pumpAndSettle();
    expect(find.text('新增區域路段'), findsOneWidget);
    expect(find.text('西門區'), findsWidgets);
    expect(find.text('南陽區'), findsWidgets);
    expect(find.text('古亭區'), findsWidgets);
    expect(find.text('大同區'), findsWidgets);
    expect(find.text('大同中山區'), findsWidgets);
    expect(find.text('8 條路'), findsWidgets);
    expect(find.text('編輯路線'), findsWidgets);

    await tester.tap(find.text('機車車隊管理'));
    await tester.pumpAndSettle();
    expect(find.text('車位方塊牆'), findsOneWidget);
    expect(find.text('分區車庫（拖曳報修）'), findsOneWidget);

    await tester.tap(find.text('開單人員管理'));
    await tester.pumpAndSettle();
    expect(find.text('人員方塊牆'), findsOneWidget);
    expect(find.text('分組看板（拖曳切換）'), findsOneWidget);
    await tester.tap(find.text('分組看板（拖曳切換）'));
    await tester.pumpAndSettle();
    expect(find.text('配發公司車（在職）'), findsOneWidget);
    expect(find.text('已停用（離職／長假）'), findsOneWidget);

    await tester.tap(find.text('歷史紀錄查詢'));
    await tester.pumpAndSettle();
    expect(find.text('月度車輛里程報表'), findsOneWidget);
  });
}
