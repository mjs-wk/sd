import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../models/dispatch_models.dart';
import '../models/officer.dart';
import '../models/patrol_area.dart';
import '../models/scooter.dart';
import 'cloud_sync_service.dart';
import 'dispatch_engine.dart';
import 'mock_data_seed.dart';

class AppState extends ChangeNotifier {
  AppState({this.enablePersistence = true}) {
    _loadSeed();
    runAutoDispatch(notify: false);
    if (enablePersistence) {
      unawaited(_hydrateFromLocal());
    }
  }

  final bool enablePersistence;

  late List<PatrolArea> _areas;
  late List<Scooter> _scooters;
  late List<Officer> _officers;
  late Map<int, Map<String, String?>> _weeklyRoster;
  late DispatchRuleConfig _ruleConfig;
  int _selectedDayIndex = 0;

  List<DispatchAssignment> _assignments = [];
  List<String> _unassignedOfficerIds = [];
  DateTime? _lastDispatchedAt;

  CloudSyncConfig _cloudConfig = const CloudSyncConfig();
  bool _isSyncing = false;
  DateTime? _lastSyncedAt;
  String? _lastSyncMessage;

  List<PatrolArea> get areas => List.unmodifiable(_areas);
  List<Scooter> get scooters => List.unmodifiable(_scooters);
  List<Officer> get officers => List.unmodifiable(_officers);
  DispatchRuleConfig get ruleConfig => _ruleConfig;
  int get selectedDayIndex => _selectedDayIndex;
  String get selectedDayLabel => MockDataSeed.weekdayLabels[_selectedDayIndex];
  List<DispatchAssignment> get assignments => List.unmodifiable(_assignments);
  List<String> get unassignedOfficerIds => List.unmodifiable(_unassignedOfficerIds);
  DateTime? get lastDispatchedAt => _lastDispatchedAt;

  CloudSyncConfig get cloudConfig => _cloudConfig;
  bool get isCloudConfigured => _cloudConfig.isConfigured;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastSyncMessage => _lastSyncMessage;

  void _loadSeed() {
    final seed = MockDataSeed.generate();
    _areas = seed.areas;
    _scooters = seed.scooters;
    _officers = seed.officers;
    _weeklyRoster = seed.weeklyRoster;
    _ruleConfig = const DispatchRuleConfig();
    _selectedDayIndex = 0;
  }

  Future<void> _hydrateFromLocal() async {
    _cloudConfig = await CloudSyncService.loadCloudConfig();
    final local = await CloudSyncService.loadLocal();
    if (local != null && local.scooters.isNotEmpty && local.areas.isNotEmpty) {
      _applyPayload(local, persist: false);
    } else {
      notifyListeners();
    }
  }

  void _applyPayload(SyncPayload payload, {bool persist = true}) {
    _scooters = payload.scooters;
    _officers = payload.officers;
    _areas = payload.areas;
    _weeklyRoster = payload.weeklyRoster;
    _ruleConfig = payload.ruleConfig;
    _selectedDayIndex = payload.selectedDayIndex;
    runAutoDispatch(keepLocks: false, notify: true, persist: persist);
  }

  void _persistLocal() {
    if (!enablePersistence) return;
    unawaited(
      CloudSyncService.saveLocal(
        SyncPayload(
          scooters: _scooters,
          officers: _officers,
          areas: _areas,
          weeklyRoster: _weeklyRoster,
          ruleConfig: _ruleConfig,
          selectedDayIndex: _selectedDayIndex,
        ),
      ),
    );
  }

  Future<void> saveCloudConfig(CloudSyncConfig config) async {
    _cloudConfig = config;
    await CloudSyncService.saveCloudConfig(config);
    notifyListeners();
  }

  Future<CloudSyncResult> pullFromGoogleSheets() async {
    _isSyncing = true;
    notifyListeners();
    final res = await CloudSyncService.pullFromGoogleSheets(_cloudConfig);
    _isSyncing = false;
    _lastSyncMessage = res.message;
    if (res.ok && !res.empty && res.payload != null) {
      _lastSyncedAt = DateTime.now();
      _applyPayload(res.payload!, persist: true);
    } else {
      notifyListeners();
    }
    return res;
  }

  Future<CloudSyncResult> pushToGoogleSheets() async {
    _isSyncing = true;
    notifyListeners();

    final exportedAssignments = _assignments.map((a) {
      final officer = officerById(a.officerId);
      final area = areaById(a.areaId);
      final scooter = scooterById(a.scooterId);
      return {
        'weekday': selectedDayLabel,
        'officerNo': officer?.employeeNo ?? '',
        'officerName': officer?.name ?? '',
        'areaCode': area?.code ?? '',
        'areaName': area?.name ?? '',
        'distanceKm': area?.distanceFromCompanyKm ?? 0,
        'plateNumber': scooter?.plateNumber ?? '',
        'model': scooter?.modelType.label ?? '',
        'batteryBars': scooter?.batteryBars ?? 0,
        'estimatedDailyKm': a.estimatedDailyKm,
        'projectedMonthlyKm': a.projectedMonthlyKm,
        'matchReason': a.matchReason,
        'warnings': a.warnings.join('；'),
      };
    }).toList();

    final res = await CloudSyncService.pushToGoogleSheets(
      config: _cloudConfig,
      payload: SyncPayload(
        scooters: _scooters,
        officers: _officers,
        areas: _areas,
        weeklyRoster: _weeklyRoster,
        ruleConfig: _ruleConfig,
        selectedDayIndex: _selectedDayIndex,
      ),
      exportedAssignments: exportedAssignments,
    );

    _isSyncing = false;
    _lastSyncMessage = res.message;
    if (res.ok) {
      _lastSyncedAt = DateTime.now();
    }
    notifyListeners();
    return res;
  }

  Future<void> resetToSampleData() async {
    await CloudSyncService.clearLocal();
    _loadSeed();
    runAutoDispatch(keepLocks: false, notify: true, persist: true);
  }

  PatrolArea? areaById(String? id) {
    if (id == null) return null;
    for (final a in _areas) {
      if (a.id == id) return a;
    }
    return null;
  }

  Scooter? scooterById(String? id) {
    if (id == null) return null;
    for (final s in _scooters) {
      if (s.id == id) return s;
    }
    return null;
  }

  Officer? officerById(String? id) {
    if (id == null) return null;
    for (final o in _officers) {
      if (o.id == id) return o;
    }
    return null;
  }

  String? rosterAreaId(int dayIndex, String officerId) {
    return _weeklyRoster[dayIndex]?[officerId];
  }

  int scheduledCountForDay(int dayIndex) {
    final map = _weeklyRoster[dayIndex] ?? {};
    var count = 0;
    for (final o in _officers) {
      if (o.isActive && map[o.id] != null) count++;
    }
    return count;
  }

  int get availableScooterCount =>
      _scooters.where((s) => s.status == ScooterStatus.available).length;

  int get warningAssignmentCount =>
      _assignments.where((a) => a.hasWarning).length;

  int get lowBatteryRestrictedCount => _scooters
      .where(
        (s) =>
            s.status == ScooterStatus.available &&
            s.modelType.isSwapRestricted &&
            s.batteryBars <= _ruleConfig.restrictedLowBatteryThreshold,
      )
      .length;

  double get averageProjectedMonthlyKm {
    if (_assignments.isEmpty) return 0;
    return _assignments.fold<double>(0, (sum, a) => sum + a.projectedMonthlyKm) /
        _assignments.length;
  }

  double get projectedMonthlyStdDev {
    if (_assignments.isEmpty) return 0;
    final avg = averageProjectedMonthlyKm;
    final variance = _assignments.fold<double>(
          0,
          (sum, a) => sum + math.pow(a.projectedMonthlyKm - avg, 2),
        ) /
        _assignments.length;
    return math.sqrt(variance);
  }

  int get ownScooterOfficerCount =>
      _officers.where((o) => o.isActive && o.usesOwnScooter).length;

  List<DispatchSlot> get ownScooterSlotsForSelectedDay {
    final dayMap = _weeklyRoster[_selectedDayIndex] ?? {};
    final list = <DispatchSlot>[];
    for (final officer in _officers) {
      if (!officer.isActive || !officer.usesOwnScooter) continue;
      final area = areaById(dayMap[officer.id]);
      if (area == null) continue;
      list.add(
        DispatchSlot(
          officer: officer,
          area: area,
          estimatedDailyKm: officer.estimateDailyKm(area),
        ),
      );
    }
    return list;
  }

  List<Scooter> get standbyScooters {
    final assignedIds = {for (final a in _assignments) a.scooterId};
    return _scooters
        .where(
          (s) => s.status == ScooterStatus.available && !assignedIds.contains(s.id),
        )
        .toList();
  }

  List<DispatchSlot> _buildSlotsForDay(int dayIndex) {
    final dayMap = _weeklyRoster[dayIndex] ?? {};
    final slots = <DispatchSlot>[];
    for (final officer in _officers) {
      if (!officer.isActive || officer.usesOwnScooter) continue;
      final areaId = dayMap[officer.id];
      final area = areaById(areaId);
      if (area == null) continue;
      slots.add(
        DispatchSlot(
          officer: officer,
          area: area,
          estimatedDailyKm: officer.estimateDailyKm(area),
        ),
      );
    }
    return slots;
  }

  void setSelectedDay(int dayIndex) {
    final clamped = dayIndex.clamp(0, 5);
    if (clamped == _selectedDayIndex) return;
    _selectedDayIndex = clamped;
    runAutoDispatch(keepLocks: false);
  }

  void runAutoDispatch({
    bool keepLocks = true,
    bool notify = true,
    bool persist = true,
  }) {
    final slots = _buildSlotsForDay(_selectedDayIndex);
    final available =
        _scooters.where((s) => s.status == ScooterStatus.available).toList();
    final locked = keepLocks
        ? _assignments.where((a) => a.isLocked).toList()
        : const <DispatchAssignment>[];

    final result = DispatchEngine.optimize(
      slots: slots,
      availableScooters: available,
      config: _ruleConfig,
      lockedAssignments: locked,
    );

    _assignments = result.assignments;
    _unassignedOfficerIds = result.unassignedOfficerIds;
    _lastDispatchedAt = DateTime.now();
    if (persist) _persistLocal();
    if (notify) notifyListeners();
  }

  void toggleLockAssignment(String officerId) {
    _assignments = _assignments.map((a) {
      if (a.officerId == officerId) {
        return a.copyWith(isLocked: !a.isLocked);
      }
      return a;
    }).toList();
    notifyListeners();
  }

  void manualAssignScooter(String officerId, String targetScooterId) {
    final idxA = _assignments.indexWhere((a) => a.officerId == officerId);
    if (idxA == -1) return;

    final currentA = _assignments[idxA];
    if (currentA.scooterId == targetScooterId) return;

    final idxB = _assignments.indexWhere((a) => a.scooterId == targetScooterId);
    final targetScooter = scooterById(targetScooterId);
    final oldScooterA = scooterById(currentA.scooterId);
    if (targetScooter == null) return;

    final avgProjected = averageProjectedMonthlyKm;
    final updated = List<DispatchAssignment>.from(_assignments);

    final officerA = officerById(currentA.officerId)!;
    final areaA = areaById(currentA.areaId)!;
    updated[idxA] = DispatchEngine.buildAssignment(
      slot: DispatchSlot(
        officer: officerA,
        area: areaA,
        estimatedDailyKm: currentA.estimatedDailyKm,
      ),
      scooter: targetScooter,
      config: _ruleConfig,
      fleetAvgProjectedKm: avgProjected,
      isLocked: true,
    );

    if (idxB != -1 && oldScooterA != null) {
      final currentB = _assignments[idxB];
      final officerB = officerById(currentB.officerId)!;
      final areaB = areaById(currentB.areaId)!;
      updated[idxB] = DispatchEngine.buildAssignment(
        slot: DispatchSlot(
          officer: officerB,
          area: areaB,
          estimatedDailyKm: currentB.estimatedDailyKm,
        ),
        scooter: oldScooterA,
        config: _ruleConfig,
        fleetAvgProjectedKm: avgProjected,
        isLocked: currentB.isLocked,
      );
    }

    _assignments = updated;
    _persistLocal();
    notifyListeners();
  }

  void updateRuleConfig(DispatchRuleConfig nextConfig) {
    _ruleConfig = nextConfig;
    runAutoDispatch();
  }

  void setRosterArea(int dayIndex, String officerId, String? areaId) {
    _weeklyRoster[dayIndex] ??= {};
    _weeklyRoster[dayIndex]![officerId] = areaId;
    if (dayIndex == _selectedDayIndex) {
      runAutoDispatch(keepLocks: true);
    } else {
      _persistLocal();
      notifyListeners();
    }
  }

  void copyRosterDayToAll(int sourceDayIndex) {
    final source = Map<String, String?>.from(_weeklyRoster[sourceDayIndex] ?? {});
    for (var day = 0; day < 6; day++) {
      _weeklyRoster[day] = Map<String, String?>.from(source);
    }
    runAutoDispatch(keepLocks: false);
  }

  void updateArea(PatrolArea updated) {
    _areas = _areas.map((a) => a.id == updated.id ? updated : a).toList();
    runAutoDispatch(keepLocks: true);
  }

  void updateScooterBattery(String scooterId, int bars) {
    _scooters = _scooters
        .map((s) => s.id == scooterId ? s.copyWith(batteryBars: bars) : s)
        .toList();
    _reEvaluateAssignments();
    _persistLocal();
    notifyListeners();
  }

  void updateScooter(Scooter updated) {
    _scooters = _scooters.map((s) => s.id == updated.id ? updated : s).toList();
    runAutoDispatch(keepLocks: true);
  }

  void addScooter(Scooter scooter) {
    _scooters = [..._scooters, scooter];
    _persistLocal();
    notifyListeners();
  }

  void toggleScooterStatus(String scooterId) {
    _scooters = _scooters.map((s) {
      if (s.id != scooterId) return s;
      final next = s.status == ScooterStatus.available
          ? ScooterStatus.maintenance
          : ScooterStatus.available;
      return s.copyWith(status: next);
    }).toList();
    runAutoDispatch(keepLocks: true);
  }

  void updateOfficer(Officer updated) {
    _officers = _officers.map((o) => o.id == updated.id ? updated : o).toList();
    runAutoDispatch(keepLocks: true);
  }

  void addOfficer(Officer officer) {
    _officers = [..._officers, officer];
    for (var day = 0; day < 6; day++) {
      _weeklyRoster[day] ??= {};
      _weeklyRoster[day]![officer.id] = officer.defaultAreaId;
    }
    _persistLocal();
    notifyListeners();
  }

  void toggleOfficerActive(String officerId) {
    _officers = _officers
        .map((o) => o.id == officerId ? o.copyWith(isActive: !o.isActive) : o)
        .toList();
    runAutoDispatch(keepLocks: true);
  }

  void toggleOfficerOwnScooter(String officerId) {
    _officers = _officers
        .map(
          (o) => o.id == officerId
              ? o.copyWith(usesOwnScooter: !o.usesOwnScooter)
              : o,
        )
        .toList();
    runAutoDispatch(keepLocks: true);
  }

  void commitEndOfDayRecords(
    List<EndOfDayRecord> records, {
    bool advanceToNextDay = true,
  }) {
    final byId = {for (final r in records) r.scooterId: r};
    _scooters = _scooters.map((s) {
      final rec = byId[s.id];
      if (rec == null) return s;
      return s.copyWith(
        batteryBars: rec.remainingBatteryBars,
        monthlyMileageKm:
            double.parse((s.monthlyMileageKm + rec.actualKm).toStringAsFixed(1)),
        totalOdometerKm:
            double.parse((s.totalOdometerKm + rec.actualKm).toStringAsFixed(1)),
      );
    }).toList();

    if (advanceToNextDay) {
      _selectedDayIndex = (_selectedDayIndex + 1) % 6;
      final nextDayOfMonth =
          _ruleConfig.currentWorkingDayOfMonth < _ruleConfig.workingDaysPerMonth
              ? _ruleConfig.currentWorkingDayOfMonth + 1
              : 1;
      _ruleConfig = _ruleConfig.copyWith(currentWorkingDayOfMonth: nextDayOfMonth);
    }

    runAutoDispatch(keepLocks: false);
  }

  void _reEvaluateAssignments() {
    final avgProjected = averageProjectedMonthlyKm;
    _assignments = _assignments.map((a) {
      final officer = officerById(a.officerId);
      final area = areaById(a.areaId);
      final scooter = scooterById(a.scooterId);
      if (officer == null || area == null || scooter == null) return a;
      return DispatchEngine.buildAssignment(
        slot: DispatchSlot(
          officer: officer,
          area: area,
          estimatedDailyKm: officer.estimateDailyKm(area),
        ),
        scooter: scooter,
        config: _ruleConfig,
        fleetAvgProjectedKm: avgProjected,
        isLocked: a.isLocked,
      );
    }).toList();
  }
}

class AppStateScope extends InheritedNotifier<AppState> {
  const AppStateScope({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in context');
    return scope!.notifier!;
  }
}
