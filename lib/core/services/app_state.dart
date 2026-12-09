import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../models/dispatch_models.dart';
import '../models/history_models.dart';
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

  /// weekStartIso ('YYYY-MM-DD' Monday) -> dayIndex (0..5) -> { officerId: areaId? }
  late Map<String, Map<int, Map<String, String?>>> _rostersByWeek;
  late DispatchRuleConfig _ruleConfig;
  late String _selectedWeekStartIso;
  int _selectedDayIndex = 0;
  List<HistoryRecord> _historyRecords = [];

  List<DispatchAssignment> _assignments = [];
  List<String> _unassignedOfficerIds = [];
  DateTime? _lastDispatchedAt;
  final Map<String, Set<String>> _pickedKeysByDate = {};

  CloudSyncConfig _cloudConfig = const CloudSyncConfig();
  bool _isSyncing = false;
  DateTime? _lastSyncedAt;
  String? _lastSyncMessage;
  int _cloudVersion = 0;
  String _cloudUpdatedAt = '';

  List<PatrolArea> get areas => List.unmodifiable(_areas);
  List<Scooter> get scooters => List.unmodifiable(_scooters);
  List<Officer> get officers => List.unmodifiable(_officers);
  DispatchRuleConfig get ruleConfig => _ruleConfig;
  String get selectedWeekStartIso => _selectedWeekStartIso;
  int get selectedDayIndex => _selectedDayIndex;
  String get selectedDayLabel => MockDataSeed.weekdayLabels[_selectedDayIndex];
  String get selectedDateIso =>
      WeekDateUtils.isoDateForWeekDay(_selectedWeekStartIso, _selectedDayIndex);
  List<DispatchAssignment> get assignments => List.unmodifiable(_assignments);
  List<String> get unassignedOfficerIds => List.unmodifiable(_unassignedOfficerIds);
  DateTime? get lastDispatchedAt => _lastDispatchedAt;
  List<HistoryRecord> get historyRecords => List.unmodifiable(_historyRecords);

  Set<String> get pickedKeyOfficerIdsForSelectedDay =>
      Set.unmodifiable(_pickedKeysByDate[selectedDateIso] ?? const <String>{});

  bool isKeyPickedForSelectedDay(String officerId) =>
      _pickedKeysByDate[selectedDateIso]?.contains(officerId) ?? false;

  void toggleKeyPickedForSelectedDay(String officerId) {
    final dateIso = selectedDateIso;
    final set = _pickedKeysByDate.putIfAbsent(dateIso, () => <String>{});
    if (!set.add(officerId)) {
      set.remove(officerId);
    }
    notifyListeners();
  }

  void clearPickedKeysForSelectedDay() {
    _pickedKeysByDate.remove(selectedDateIso);
    notifyListeners();
  }

  CloudSyncConfig get cloudConfig => _cloudConfig;
  bool get isCloudConfigured => _cloudConfig.isConfigured;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastSyncMessage => _lastSyncMessage;
  int get cloudVersion => _cloudVersion;
  String get cloudUpdatedAt => _cloudUpdatedAt;

  List<String> get availableHistoryMonths {
    final months = _historyRecords.map((r) => r.yearMonth).where((m) => m.isNotEmpty).toSet().toList();
    months.sort((a, b) => b.compareTo(a));
    return months;
  }

  List<String> availableHistoryDates({String? yearMonth}) {
    final dates = _historyRecords
        .where((r) => yearMonth == null || yearMonth.isEmpty || r.yearMonth == yearMonth)
        .map((r) => r.dateIso)
        .toSet()
        .toList();
    dates.sort((a, b) => b.compareTo(a));
    return dates;
  }

  void _loadSeed() {
    final seed = MockDataSeed.generate();
    _areas = seed.areas;
    _scooters = seed.scooters;
    _officers = seed.officers;
    _rostersByWeek = seed.rostersByWeek;
    _selectedWeekStartIso = seed.initialWeekStartIso;
    _historyRecords = seed.historyRecords;
    _ruleConfig = const DispatchRuleConfig();
    _selectedDayIndex = 0;
  }

  Future<void> _hydrateFromLocal() async {
    _cloudConfig = await CloudSyncService.loadCloudConfig();
    final ver = await CloudSyncService.loadCloudVersion();
    _cloudVersion = ver.version;
    _cloudUpdatedAt = ver.updatedAt;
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
    _rostersByWeek = payload.rostersByWeek;
    _ruleConfig = payload.ruleConfig;
    _selectedWeekStartIso = payload.selectedWeekStartIso;
    _selectedDayIndex = payload.selectedDayIndex;
    _historyRecords = payload.historyRecords;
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
          rostersByWeek: _rostersByWeek,
          ruleConfig: _ruleConfig,
          selectedWeekStartIso: _selectedWeekStartIso,
          selectedDayIndex: _selectedDayIndex,
          historyRecords: _historyRecords,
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
    if (res.ok) {
      if (res.serverVersion != null) {
        _cloudVersion = res.serverVersion!;
        _cloudUpdatedAt = res.serverUpdatedAt ?? '';
        unawaited(CloudSyncService.saveCloudVersion(_cloudVersion, _cloudUpdatedAt));
      }
      if (!res.empty && res.payload != null) {
        _lastSyncedAt = DateTime.now();
        _applyPayload(res.payload!, persist: true);
        return res;
      }
    }
    notifyListeners();
    return res;
  }

  Future<CloudSyncResult> pushToGoogleSheets({bool force = false}) async {
    _isSyncing = true;
    notifyListeners();

    final exportedAssignments = _assignments.map((a) {
      final officer = officerById(a.officerId);
      final area = areaById(a.areaId);
      final scooter = scooterById(a.scooterId);
      return {
        'date': selectedDateIso,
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
        rostersByWeek: _rostersByWeek,
        ruleConfig: _ruleConfig,
        selectedWeekStartIso: _selectedWeekStartIso,
        selectedDayIndex: _selectedDayIndex,
        historyRecords: _historyRecords,
      ),
      exportedAssignments: exportedAssignments,
      expectedVersion: _cloudVersion,
      force: force,
    );

    _isSyncing = false;
    _lastSyncMessage = res.message;
    if (res.ok) {
      _lastSyncedAt = DateTime.now();
      if (res.serverVersion != null) {
        _cloudVersion = res.serverVersion!;
        _cloudUpdatedAt = res.serverUpdatedAt ?? '';
        unawaited(CloudSyncService.saveCloudVersion(_cloudVersion, _cloudUpdatedAt));
      }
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

  bool hasRosterForWeek(String weekStartIso) {
    final weekMap = _rostersByWeek[weekStartIso];
    if (weekMap == null) return false;
    for (final dayMap in weekMap.values) {
      if (dayMap.values.any((v) => v != null)) return true;
    }
    return false;
  }

  String? rosterAreaIdForWeek(String weekStartIso, int dayIndex, String officerId) {
    return _rostersByWeek[weekStartIso]?[dayIndex]?[officerId];
  }

  int scheduledCountForWeekDay(String weekStartIso, int dayIndex) {
    final map = _rostersByWeek[weekStartIso]?[dayIndex] ?? {};
    var count = 0;
    for (final o in _officers) {
      if (o.isActive && map[o.id] != null) count++;
    }
    return count;
  }

  String? rosterAreaId(int dayIndex, String officerId) {
    return rosterAreaIdForWeek(_selectedWeekStartIso, dayIndex, officerId);
  }

  int scheduledCountForDay(int dayIndex) {
    return scheduledCountForWeekDay(_selectedWeekStartIso, dayIndex);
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
    final dayMap = _rostersByWeek[_selectedWeekStartIso]?[_selectedDayIndex] ?? {};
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

  List<DispatchSlot> _buildSlotsForDay(String weekStartIso, int dayIndex) {
    final dayMap = _rostersByWeek[weekStartIso]?[dayIndex] ?? {};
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

  void setSelectedWeek(String weekStartIso) {
    if (_selectedWeekStartIso == weekStartIso) return;
    _selectedWeekStartIso = weekStartIso;
    runAutoDispatch(keepLocks: false);
  }

  void shiftSelectedWeek(int deltaWeeks) {
    setSelectedWeek(WeekDateUtils.shiftWeek(_selectedWeekStartIso, deltaWeeks));
  }

  void setSelectedDay(int dayIndex) {
    final clamped = dayIndex.clamp(0, 6);
    if (clamped == _selectedDayIndex) return;
    _selectedDayIndex = clamped;
    runAutoDispatch(keepLocks: false);
  }

  /// Jumps directly to the week & weekday corresponding to [pickedDate].
  void setSelectedDate(DateTime pickedDate) {
    final monday = WeekDateUtils.activeWorkWeekMonday(pickedDate);
    final mondayIso = WeekDateUtils.toIsoDate(monday);
    final dayIdx = (pickedDate.weekday - 1).clamp(0, 6);
    if (_selectedWeekStartIso == mondayIso && _selectedDayIndex == dayIdx) {
      return;
    }
    _selectedWeekStartIso = mondayIso;
    _selectedDayIndex = dayIdx;
    runAutoDispatch(keepLocks: false);
  }

  void runAutoDispatch({
    bool keepLocks = true,
    bool notify = true,
    bool persist = true,
  }) {
    final slots = _buildSlotsForDay(_selectedWeekStartIso, _selectedDayIndex);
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

  void unlockAllAssignments() {
    if (!_assignments.any((a) => a.isLocked)) return;
    _assignments = _assignments.map((a) => a.copyWith(isLocked: false)).toList();
    notifyListeners();
  }

  bool isScooterLocked(String scooterId) =>
      _assignments.any((a) => a.scooterId == scooterId && a.isLocked);

  bool manualAssignScooter(
    String officerId,
    String targetScooterId, {
    bool lockAssigned = false,
  }) {
    final idxA = _assignments.indexWhere((a) => a.officerId == officerId);
    if (idxA == -1) return false;

    final currentA = _assignments[idxA];
    if (currentA.scooterId == targetScooterId) return false;
    if (currentA.isLocked) return false;

    final idxB = _assignments.indexWhere((a) => a.scooterId == targetScooterId);
    if (idxB != -1 && _assignments[idxB].isLocked) return false;

    final targetScooter = scooterById(targetScooterId);
    final oldScooterA = scooterById(currentA.scooterId);
    if (targetScooter == null) return false;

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
      isLocked: lockAssigned ? true : currentA.isLocked,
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
    return true;
  }

  void updateRuleConfig(DispatchRuleConfig nextConfig) {
    _ruleConfig = nextConfig;
    runAutoDispatch();
  }

  void setRosterAreaForWeek(
    String weekStartIso,
    int dayIndex,
    String officerId,
    String? areaId,
  ) {
    _rostersByWeek[weekStartIso] ??= {for (var d = 0; d < 7; d++) d: {}};
    _rostersByWeek[weekStartIso]![dayIndex] ??= {};
    _rostersByWeek[weekStartIso]![dayIndex]![officerId] = areaId;
    if (weekStartIso == _selectedWeekStartIso && dayIndex == _selectedDayIndex) {
      runAutoDispatch(keepLocks: true);
    } else {
      _persistLocal();
      notifyListeners();
    }
  }

  void copyRosterDayToAllForWeek(String weekStartIso, int sourceDayIndex) {
    _rostersByWeek[weekStartIso] ??= {for (var d = 0; d < 7; d++) d: {}};
    final source =
        Map<String, String?>.from(_rostersByWeek[weekStartIso]![sourceDayIndex] ?? {});
    for (var day = 0; day < 7; day++) {
      _rostersByWeek[weekStartIso]![day] = Map<String, String?>.from(source);
    }
    if (weekStartIso == _selectedWeekStartIso) {
      runAutoDispatch(keepLocks: false);
    } else {
      _persistLocal();
      notifyListeners();
    }
  }

  /// Copies the entire 6-day roster from the previous week into [targetWeekStartIso].
  /// If previous week is empty, initializes from each officer's default area.
  void copyRosterFromPreviousWeek(String targetWeekStartIso) {
    final prevWeekIso = WeekDateUtils.shiftWeek(targetWeekStartIso, -1);
    final prevWeek = _rostersByWeek[prevWeekIso];
    final nextWeek = <int, Map<String, String?>>{};

    if (prevWeek != null && hasRosterForWeek(prevWeekIso)) {
      for (var d = 0; d < 7; d++) {
        nextWeek[d] = Map<String, String?>.from(prevWeek[d] ?? {});
      }
    } else {
      for (var d = 0; d < 7; d++) {
        nextWeek[d] = {
          for (final o in _officers) o.id: o.isActive ? o.defaultAreaId : null,
        };
      }
    }

    _rostersByWeek[targetWeekStartIso] = nextWeek;
    if (targetWeekStartIso == _selectedWeekStartIso) {
      runAutoDispatch(keepLocks: false);
    } else {
      _persistLocal();
      notifyListeners();
    }
  }

  void updateArea(PatrolArea updated) {
    _areas = _areas.map((a) => a.id == updated.id ? updated : a).toList();
    runAutoDispatch(keepLocks: true);
  }

  void addArea(PatrolArea area) {
    _areas = [..._areas, area];
    _persistLocal();
    notifyListeners();
  }

  void updateScooterBattery(String scooterId, int bars) {
    _scooters = _scooters
        .map((s) => s.id == scooterId ? s.copyWith(batteryBars: bars) : s)
        .toList();
    _reEvaluateAssignments();
    _persistLocal();
    notifyListeners();
  }

  void addScooterMileage(String scooterId, double deltaKm) {
    _scooters = _scooters.map((s) {
      if (s.id != scooterId) return s;
      final nextMonthly =
          double.parse((s.monthlyMileageKm + deltaKm).clamp(0.0, 99999.0).toStringAsFixed(1));
      final nextOdo =
          double.parse((s.totalOdometerKm + deltaKm).clamp(0.0, 999999.0).toStringAsFixed(1));
      return s.copyWith(
        monthlyMileageKm: nextMonthly,
        totalOdometerKm: nextOdo,
      );
    }).toList();
    _reEvaluateAssignments();
    _persistLocal();
    notifyListeners();
  }

  void setScooterStatus(String scooterId, ScooterStatus status) {
    var changed = false;
    _scooters = _scooters.map((s) {
      if (s.id != scooterId || s.status == status) return s;
      changed = true;
      return s.copyWith(status: status);
    }).toList();
    if (changed) {
      runAutoDispatch(keepLocks: true);
    }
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
    for (final weekMap in _rostersByWeek.values) {
      for (var day = 0; day < 7; day++) {
        weekMap[day] ??= {};
        weekMap[day]![officer.id] = officer.defaultAreaId;
      }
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

  /// Archives the current day's dispatch & end-of-day readings into [historyRecords],
  /// updates scooter mileages & batteries, and optionally advances to the next workday
  /// (crossing into next week automatically after Saturday!).
  void commitEndOfDayRecords(
    List<EndOfDayRecord> records, {
    bool advanceToNextDay = true,
  }) {
    final byId = {for (final r in records) r.scooterId: r};
    final dateIso = selectedDateIso;
    final weekStart = _selectedWeekStartIso;
    final dayLabel = selectedDayLabel;

    // 1. Archive today's records (replacing any existing snapshot for the same date).
    final newDayHistory = <HistoryRecord>[];
    for (final a in _assignments) {
      final officer = officerById(a.officerId);
      final area = areaById(a.areaId);
      final scooter = scooterById(a.scooterId);
      final rec = byId[a.scooterId];
      if (officer == null || area == null || scooter == null) continue;
      newDayHistory.add(
        HistoryRecord(
          dateIso: dateIso,
          weekStartIso: weekStart,
          weekdayLabel: dayLabel,
          officerId: officer.id,
          officerNo: officer.employeeNo,
          officerName: officer.name,
          areaId: area.id,
          areaCode: area.code,
          areaName: area.name,
          distanceKm: area.distanceFromCompanyKm,
          scooterId: scooter.id,
          plateNumber: scooter.plateNumber,
          modelLabel: scooter.modelType.label,
          estimatedDailyKm: a.estimatedDailyKm,
          actualKm: rec?.actualKm ?? a.estimatedDailyKm,
          endBatteryBars: scooter.modelType.isCompanyBattery
              ? 0
              : (rec?.remainingBatteryBars ?? scooter.batteryBars),
        ),
      );
    }

    for (final slot in ownScooterSlotsForSelectedDay) {
      newDayHistory.add(
        HistoryRecord(
          dateIso: dateIso,
          weekStartIso: weekStart,
          weekdayLabel: dayLabel,
          officerId: slot.officer.id,
          officerNo: slot.officer.employeeNo,
          officerName: slot.officer.name,
          areaId: slot.area.id,
          areaCode: slot.area.code,
          areaName: slot.area.name,
          distanceKm: slot.area.distanceFromCompanyKm,
          scooterId: '',
          plateNumber: '自備電動車',
          modelLabel: '自備電動車',
          estimatedDailyKm: slot.estimatedDailyKm,
          actualKm: slot.estimatedDailyKm,
          endBatteryBars: 0,
          isOwnScooter: true,
        ),
      );
    }

    _historyRecords = [
      ...newDayHistory,
      ..._historyRecords.where((h) => h.dateIso != dateIso),
    ];

    // 2. Update scooters' monthly mileage, odometer, and battery bars.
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

    // 3. Optionally advance to next workday (Sun -> next week Mon).
    if (advanceToNextDay) {
      if (_selectedDayIndex < 6) {
        _selectedDayIndex++;
      } else {
        _selectedDayIndex = 0;
        _selectedWeekStartIso = WeekDateUtils.shiftWeek(_selectedWeekStartIso, 1);
      }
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
