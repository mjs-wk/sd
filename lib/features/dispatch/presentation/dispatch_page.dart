import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/dispatch_models.dart';
import '../../../core/models/history_models.dart';
import '../../../core/models/scooter.dart';
import '../../../core/services/app_state.dart';
import '../../../core/services/dispatch_engine.dart';
import '../../../core/services/mock_data_seed.dart';
import '../../../core/widgets/status_widgets.dart';
import 'dispatch_rules_dialog.dart';
import 'end_of_day_sheet.dart';

enum _DispatchViewMode { wall, zones, morning }

enum _DispatchFilter { all, restricted, lowBattery, warnings, locked }

class DispatchPage extends StatefulWidget {
  const DispatchPage({super.key});

  @override
  State<DispatchPage> createState() => _DispatchPageState();
}

class _DispatchPageState extends State<DispatchPage> {
  _DispatchViewMode _viewMode = _DispatchViewMode.wall;
  _DispatchFilter _filter = _DispatchFilter.all;
  String _searchQuery = '';
  String? _selectedScooterId;

  Color _modelAccent(ScooterModelType type) => switch (type) {
        ScooterModelType.modelE => const Color(0xFF1D4ED8),
        ScooterModelType.modelHong => const Color(0xFF7E22CE),
        ScooterModelType.modelGo => const Color(0xFFC2410C),
        ScooterModelType.modelHua => const Color(0xFF0F766E),
      };

  String _modelSwapNote(ScooterModelType type) => switch (type) {
        ScooterModelType.modelGo => '10-16點換電',
        ScooterModelType.modelHua => '公司充飽',
        ScooterModelType.modelE || ScooterModelType.modelHong => '隨時換電',
      };

  List<DispatchAssignment> _filterAssignments(AppState state) {
    final config = state.ruleConfig;
    final q = _searchQuery.trim().toLowerCase();

    return state.assignments.where((a) {
      final officer = state.officerById(a.officerId);
      final area = state.areaById(a.areaId);
      final scooter = state.scooterById(a.scooterId);
      if (officer == null || area == null || scooter == null) return false;

      if (_filter == _DispatchFilter.restricted &&
          !scooter.modelType.isSwapRestricted) {
        return false;
      }
      if (_filter == _DispatchFilter.lowBattery &&
          (scooter.modelType.isCompanyBattery ||
              scooter.batteryBars > config.restrictedLowBatteryThreshold)) {
        return false;
      }
      if (_filter == _DispatchFilter.warnings && !a.hasWarning) {
        return false;
      }
      if (_filter == _DispatchFilter.locked && !a.isLocked) {
        return false;
      }

      if (q.isNotEmpty) {
        final match = officer.name.toLowerCase().contains(q) ||
            officer.employeeNo.toLowerCase().contains(q) ||
            area.matchesQuery(q) ||
            scooter.plateNumber.toLowerCase().contains(q) ||
            scooter.modelType.label.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  void _showLockedHint(BuildContext context, String officerName) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$officerName 的配車已鎖定，請先點右上角鎖頭解鎖再換車'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _performScooterAssign(
    BuildContext context,
    AppState state,
    String targetOfficerId,
    String incomingScooterId,
  ) {
    final targetIdx =
        state.assignments.indexWhere((a) => a.officerId == targetOfficerId);
    if (targetIdx == -1) return;
    final targetAssignment = state.assignments[targetIdx];
    if (targetAssignment.scooterId == incomingScooterId) {
      setState(() => _selectedScooterId = null);
      return;
    }

    final targetOfficer = state.officerById(targetOfficerId);
    final oldScooter = state.scooterById(targetAssignment.scooterId);
    final incomingScooter = state.scooterById(incomingScooterId);
    final sourceAssignment = state.assignments
        .where((a) => a.scooterId == incomingScooterId)
        .firstOrNull;
    final sourceOfficer = sourceAssignment == null
        ? null
        : state.officerById(sourceAssignment.officerId);

    if (targetAssignment.isLocked) {
      _showLockedHint(context, targetOfficer?.name ?? '此人員');
      return;
    }
    if (sourceAssignment != null && sourceAssignment.isLocked) {
      _showLockedHint(context, sourceOfficer?.name ?? '來源人員');
      return;
    }

    final changed =
        state.manualAssignScooter(targetOfficerId, incomingScooterId);
    if (!changed) return;
    setState(() => _selectedScooterId = null);

    final String message;
    if (sourceOfficer != null && targetOfficer != null) {
      message = '已互換 ${targetOfficer.name} ↔ ${sourceOfficer.name} 的配車';
    } else if (incomingScooter != null && oldScooter != null) {
      message =
          '已換上備用車 ${incomingScooter.plateNumber}，${oldScooter.plateNumber} 退回備用區';
    } else {
      message = '已更新配車';
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _handleScooterPillTap(
    BuildContext context,
    AppState state, {
    required String scooterId,
    String? targetOfficerId,
  }) {
    if (targetOfficerId != null) {
      final target = state.assignments
          .where((a) => a.officerId == targetOfficerId)
          .firstOrNull;
      if (target != null && target.isLocked) {
        final name = state.officerById(targetOfficerId)?.name ?? '此人員';
        _showLockedHint(context, name);
        return;
      }
    }

    if (_selectedScooterId != null &&
        targetOfficerId != null &&
        _selectedScooterId != scooterId) {
      _performScooterAssign(context, state, targetOfficerId, _selectedScooterId!);
    } else {
      setState(() {
        _selectedScooterId = _selectedScooterId == scooterId ? null : scooterId;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final config = state.ruleConfig;
    final filtered = _filterAssignments(state);

    // Clear stale tap selection if scooter disappeared or got locked
    if (_selectedScooterId != null &&
        (state.scooterById(_selectedScooterId) == null ||
            state.isScooterLocked(_selectedScooterId!))) {
      _selectedScooterId = null;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 960;

        if (!isDesktop) {
          // Mobile / compact: unified scroll view avoids cramped vertical viewports
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              _buildTopControlArea(context, state, config, isDesktop: false),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildKpiStrip(state, config, width - 24),
                    if (_selectedScooterId != null) ...[
                      const SizedBox(height: 10),
                      _buildSelectionBanner(state),
                    ],
                    const SizedBox(height: 12),
                    _buildWorkspaceBody(
                      context,
                      state,
                      config,
                      filtered,
                      availableWidth: width - 24,
                      isSplitDesktop: false,
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        // Desktop: fixed compact header + spacious scrollable board
        final isSplitDesktop =
            width >= 1080 && _viewMode == _DispatchViewMode.wall;
        return Column(
          children: [
            _buildTopControlArea(context, state, config, isDesktop: true),
            const Divider(height: 1),
            Expanded(
              child: isSplitDesktop
                  ? _buildDesktopSplitWall(context, state, config, filtered)
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildKpiStrip(state, config, width - 40),
                          if (_selectedScooterId != null) ...[
                            const SizedBox(height: 10),
                            _buildSelectionBanner(state),
                          ],
                          const SizedBox(height: 14),
                          _buildWorkspaceBody(
                            context,
                            state,
                            config,
                            filtered,
                            availableWidth: width - 40,
                            isSplitDesktop: false,
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDesktopSplitWall(
    BuildContext context,
    AppState state,
    DispatchRuleConfig config,
    List<DispatchAssignment> filtered,
  ) {
    final standby = state.standbyScooters;
    final ownSlots = state.ownScooterSlotsForSelectedDay;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, leftConstraints) {
              final innerWidth = (leftConstraints.maxWidth - 36).clamp(320.0, 2400.0);
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildKpiStrip(state, config, innerWidth),
                    const SizedBox(height: 10),
                    if (_selectedScooterId != null) ...[
                      _buildSelectionBanner(state),
                      const SizedBox(height: 10),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Icon(
                              Icons.touch_app_outlined,
                              size: 15,
                              color: Colors.grey.shade600,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '拖曳任一機車膠囊到另一方塊即可兩兩互換，或從右側備用車庫拉車上場替換；電量格可直接點按修改。',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (filtered.isEmpty)
                      _buildEmptyFilterState()
                    else
                      _buildTileGrid(
                        context,
                        state,
                        filtered,
                        availableWidth: innerWidth,
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        // Right docked Standby Garage & Own Scooter panel
        Container(
          width: 288,
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            border: Border(left: BorderSide(color: Colors.grey.shade200)),
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 14, 14, 24),
            children: [
              _buildStandbyPanel(context, state, standby),
              const SizedBox(height: 12),
              _buildOwnScooterPanel(ownSlots),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWorkspaceBody(
    BuildContext context,
    AppState state,
    DispatchRuleConfig config,
    List<DispatchAssignment> filtered, {
    required double availableWidth,
    required bool isSplitDesktop,
  }) {
    switch (_viewMode) {
      case _DispatchViewMode.wall:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_selectedScooterId == null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  '💡 可拖曳或先點擊任一機車膠囊，再點擊目標方塊完成互換／替換。',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
            if (filtered.isEmpty)
              _buildEmptyFilterState()
            else
              _buildTileGrid(
                context,
                state,
                filtered,
                availableWidth: availableWidth,
              ),
            const SizedBox(height: 14),
            _buildStandbyPanel(context, state, state.standbyScooters),
            const SizedBox(height: 12),
            _buildOwnScooterPanel(state.ownScooterSlotsForSelectedDay),
          ],
        );
      case _DispatchViewMode.zones:
        return _buildZonesBoard(
          context,
          state,
          config,
          filtered,
          availableWidth: availableWidth,
        );
      case _DispatchViewMode.morning:
        return _buildMorningBoard(
          context,
          state,
          config,
          filtered,
          availableWidth: availableWidth,
        );
    }
  }

  Widget _buildTopControlArea(
    BuildContext context,
    AppState state,
    DispatchRuleConfig config, {
    required bool isDesktop,
  }) {
    final todayIso = WeekDateUtils.toIsoDate(DateTime.now());
    final isViewingToday = state.selectedDateIso == todayIso;
    final lockedCount = state.assignments.where((a) => a.isLocked).length;

    final modeGroup = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SelectablePill(
          label: '配車方塊牆',
          icon: Icons.grid_view_rounded,
          selected: _viewMode == _DispatchViewMode.wall,
          onTap: () => setState(() => _viewMode = _DispatchViewMode.wall),
        ),
        SelectablePill(
          label: '安全分區看板',
          icon: Icons.view_agenda_outlined,
          selected: _viewMode == _DispatchViewMode.zones,
          onTap: () => setState(() => _viewMode = _DispatchViewMode.zones),
        ),
        SelectablePill(
          label: '${config.departTime} 領車大字板',
          icon: Icons.vpn_key_outlined,
          selected: _viewMode == _DispatchViewMode.morning,
          onTap: () => setState(() {
            _viewMode = _DispatchViewMode.morning;
            _selectedScooterId = null;
          }),
        ),
      ],
    );

    final searchAndFilters = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: isDesktop ? 210 : double.infinity,
          child: TextField(
            decoration: const InputDecoration(
              hintText: '搜尋姓名、路段、車牌...',
              prefixIcon: Icon(Icons.search, size: 18),
            ),
            onChanged: (v) => setState(() => _searchQuery = v),
          ),
        ),
        _buildFilterChip(
          '全部 (${state.assignments.length})',
          _DispatchFilter.all,
        ),
        _buildFilterChip('GO 新車型', _DispatchFilter.restricted),
        _buildFilterChip(
          '低電 ≤${config.restrictedLowBatteryThreshold}格',
          _DispatchFilter.lowBattery,
        ),
        _buildFilterChip(
          '衝突 (${state.warningAssignmentCount})',
          _DispatchFilter.warnings,
        ),
        _buildFilterChip(
          '已鎖定 ($lockedCount)',
          _DispatchFilter.locked,
        ),
        if (lockedCount > 0)
          TextButton.icon(
            onPressed: state.unlockAllAssignments,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const Icon(Icons.lock_open, size: 15),
            label: const Text('全部解鎖', style: TextStyle(fontSize: 12)),
          ),
      ],
    );

    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 20 : 14,
        10,
        isDesktop ? 20 : 14,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 1: Mode Switcher (left) + Primary Actions (right)
          Wrap(
            alignment:
                isDesktop ? WrapAlignment.spaceBetween : WrapAlignment.start,
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              modeGroup,
              _buildActionButtons(context, state, config),
            ],
          ),
          const SizedBox(height: 8),
          // Row 2: Week/Days (left) + Search/Filters (right on wide screens, wraps cleanly on medium)
          if (isDesktop)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildWeekPickerChip(context, state),
                    if (!isViewingToday)
                      FilledButton.tonalIcon(
                        onPressed: () => state.setSelectedDate(DateTime.now()),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.today, size: 15),
                        label: const Text('回今天', style: TextStyle(fontSize: 12)),
                      ),
                    for (var i = 0; i < MockDataSeed.weekdayLabels.length; i++)
                      SelectablePill(
                        label:
                            '${MockDataSeed.weekdayLabels[i]} ${WeekDateUtils.shortMonthDay(WeekDateUtils.dateForWeekDay(state.selectedWeekStartIso, i))}',
                        selected: state.selectedDayIndex == i,
                        onTap: () {
                          setState(() => _selectedScooterId = null);
                          state.setSelectedDay(i);
                        },
                      ),
                  ],
                ),
                searchAndFilters,
              ],
            )
          else ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _buildWeekPickerChip(context, state),
                if (!isViewingToday)
                  TextButton.icon(
                    onPressed: () => state.setSelectedDate(DateTime.now()),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    icon: const Icon(Icons.today, size: 15),
                    label: const Text('回今天', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(MockDataSeed.weekdayLabels.length, (i) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: SelectablePill(
                      label:
                          '${MockDataSeed.weekdayLabels[i]} ${WeekDateUtils.shortMonthDay(WeekDateUtils.dateForWeekDay(state.selectedWeekStartIso, i))}',
                      selected: state.selectedDayIndex == i,
                      onTap: () {
                        setState(() => _selectedScooterId = null);
                        state.setSelectedDay(i);
                      },
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 8),
            searchAndFilters,
          ],
        ],
      ),
    );
  }

  Widget _buildWeekPickerChip(BuildContext context, AppState state) {
    final start = WeekDateUtils.parseIsoDate(state.selectedWeekStartIso);
    final end = WeekDateUtils.dateForWeekDay(state.selectedWeekStartIso, 6);
    final rel = WeekDateUtils.relativeWeekBadge(
      state.selectedWeekStartIso,
      DateTime.now(),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '上一週',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              setState(() => _selectedScooterId = null);
              state.shiftSelectedWeek(-1);
            },
            icon: const Icon(Icons.chevron_left, size: 18),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _pickDateFromCalendar(context, state),
            child: Tooltip(
              message: '點擊開啟日曆選擇年／月／日',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      size: 15,
                      color: Color(0xFF1A56DB),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${start.year}/${WeekDateUtils.shortMonthDay(start)}–${WeekDateUtils.shortMonthDay(end)} ($rel)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down, size: 16),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '下一週',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              setState(() => _selectedScooterId = null);
              state.shiftSelectedWeek(1);
            },
            icon: const Icon(Icons.chevron_right, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(
    BuildContext context,
    AppState state,
    DispatchRuleConfig config,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: () {
            state.runAutoDispatch(keepLocks: true);
            setState(() => _selectedScooterId = null);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    '已完成 ${state.selectedDayLabel} 智慧配車：共配對 ${state.assignments.length} 組，衝突 ${state.warningAssignmentCount} 筆',
                  ),
                  duration: const Duration(seconds: 2),
                ),
              );
          },
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
          ),
          icon: const Icon(Icons.auto_awesome, size: 16),
          label: const Text('一鍵智慧配車'),
        ),
        FilledButton.tonalIcon(
          onPressed: () async {
            final saved = await showDialog<bool>(
              context: context,
              builder: (_) => const EndOfDaySheet(),
            );
            if (saved == true && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '收班里程與電量已更新，並已產生 ${state.selectedDayLabel} 配車方案',
                  ),
                ),
              );
            }
          },
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
          ),
          icon: const Icon(Icons.fact_check_outlined, size: 16),
          label: const Text('收班錄里程電量'),
        ),
        OutlinedButton.icon(
          onPressed: () => _openLineAnnouncementDialog(context, state),
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
          ),
          icon: const Icon(Icons.content_copy_outlined, size: 15),
          label: const Text('LINE 公告'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final updated = await showDialog<DispatchRuleConfig>(
              context: context,
              builder: (_) => DispatchRulesDialog(initialConfig: config),
            );
            if (updated != null) {
              state.updateRuleConfig(updated);
            }
          },
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
          ),
          icon: const Icon(Icons.tune, size: 15),
          label: const Text('規則設定'),
        ),
      ],
    );
  }

  Widget _buildKpiStrip(
    AppState state,
    DispatchRuleConfig config,
    double availWidth,
  ) {
    final standbyCount = state.standbyScooters.length;
    final ownCount = state.ownScooterSlotsForSelectedDay.length;

    final kpis = [
      _KpiTile(
        label: '已配公司車 / 可用車',
        value: '${state.assignments.length} / ${state.availableScooterCount}',
        sub: '備用輪休 $standbyCount 台 · 自備車 $ownCount 人',
        color: const Color(0xFF1A56DB),
      ),
      _KpiTile(
        label: 'GO 新車型低電',
        value: '${state.lowBatteryRestrictedCount} 台',
        sub:
            '≤${config.restrictedLowBatteryThreshold}格限≤${config.restrictedLowBatteryMaxDistanceKm.toStringAsFixed(1)}km',
        color: const Color(0xFFC2410C),
      ),
      _KpiTile(
        label: '約束衝突警示',
        value: '${state.warningAssignmentCount} 筆',
        sub: state.warningAssignmentCount == 0 ? '全部合規' : '請拖曳換車或點智慧配車',
        color: state.warningAssignmentCount == 0
            ? const Color(0xFF15803D)
            : const Color(0xFFDC2626),
      ),
      _KpiTile(
        label: '預計全隊月均里程',
        value: '${state.averageProjectedMonthlyKm.toStringAsFixed(0)} km',
        sub: '標準差 ±${state.projectedMonthlyStdDev.toStringAsFixed(0)} km',
        color: const Color(0xFF0F766E),
      ),
    ];

    if (availWidth >= 660) {
      return Row(
        children: [
          for (var i = 0; i < kpis.length; i++) ...[
            Expanded(child: kpis[i]),
            if (i != kpis.length - 1) const SizedBox(width: 8),
          ],
        ],
      );
    }

    final cols = 2;
    const spacing = 8.0;
    final tileW = ((availWidth - spacing) / cols).clamp(140.0, 420.0);
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final k in kpis) SizedBox(width: tileW, child: k),
      ],
    );
  }

  Widget _buildSelectionBanner(AppState state) {
    final scooter = state.scooterById(_selectedScooterId);
    if (scooter == null) return const SizedBox.shrink();
    final accent = _modelAccent(scooter.modelType);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF93C5FD)),
      ),
      child: Row(
        children: [
          Icon(Icons.swap_horiz, size: 18, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '已選取 ${scooter.plateNumber}（${scooter.modelType.shortLabel}），請點擊任一配車方塊即可互換／替換',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E3A8A),
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _selectedScooterId = null),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyFilterState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Icon(Icons.inbox_outlined, size: 36, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          Text(
            '目前篩選條件下尚無配車紀錄',
            style: TextStyle(fontSize: 13.5, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildTileGrid(
    BuildContext context,
    AppState state,
    List<DispatchAssignment> items, {
    required double availableWidth,
  }) {
    const spacing = 10.0;
    final int cols;
    if (availableWidth >= 1080) {
      cols = 4;
    } else if (availableWidth >= 780) {
      cols = 3;
    } else if (availableWidth >= 500) {
      cols = 2;
    } else {
      cols = 1;
    }
    final tileWidth =
        ((availableWidth - spacing * (cols - 1)) / cols).clamp(220.0, 900.0);

    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final a in items)
          SizedBox(
            width: cols == 1 ? availableWidth : tileWidth,
            child: _buildDispatchTile(context, state, a),
          ),
      ],
    );
  }

  Widget _buildDispatchTile(
    BuildContext context,
    AppState state,
    DispatchAssignment a,
  ) {
    final officer = state.officerById(a.officerId);
    final area = state.areaById(a.areaId);
    final scooter = state.scooterById(a.scooterId);
    if (officer == null || area == null || scooter == null) {
      return const SizedBox.shrink();
    }

    final config = state.ruleConfig;
    final accent = _modelAccent(scooter.modelType);
    final isSelected = _selectedScooterId == scooter.id;
    final remainingKm = (config.monthlyQuotaKm - a.projectedMonthlyKm).round();
    final isOverQuota = remainingKm < 0;

    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          !a.isLocked && details.data != scooter.id,
      onAcceptWithDetails: (details) =>
          _performScooterAssign(context, state, a.officerId, details.data),
      builder: (context, candidateData, rejectedData) {
        final isDragHover = candidateData.isNotEmpty;
        final Color borderColor;
        final double borderWidth;
        if (isDragHover) {
          borderColor = const Color(0xFF1A56DB);
          borderWidth = 2.0;
        } else if (a.hasWarning) {
          borderColor = const Color(0xFFDC2626);
          borderWidth = 1.6;
        } else if (a.isLocked) {
          borderColor = const Color(0xFF2563EB);
          borderWidth = 1.4;
        } else {
          borderColor = Colors.grey.shade200;
          borderWidth = 1.0;
        }

        final bgColor = isDragHover
            ? const Color(0xFFEFF6FF)
            : a.hasWarning
                ? const Color(0xFFFEF2F2)
                : a.isLocked
                    ? const Color(0xFFF8FBFF)
                    : Colors.white;

        final pillContent = _buildScooterPillContent(
          scooter: scooter,
          accent: accent,
          remainingKm: remainingKm,
          isOverQuota: isOverQuota,
          config: config,
          isSelected: isSelected,
          isLocked: a.isLocked,
          interactiveBattery: true,
          onBatteryChanged: (bars) =>
              state.updateScooterBattery(scooter.id, bars),
        );

        return InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _selectedScooterId != null && _selectedScooterId != scooter.id
              ? () => _performScooterAssign(
                    context,
                    state,
                    a.officerId,
                    _selectedScooterId!,
                  )
              : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: borderWidth),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top: Officer + Distance + Lock + Swap button
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              officer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          DistanceBadge(
                            area: area,
                            restrictedMaxKm:
                                config.restrictedLowBatteryMaxDistanceKm,
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () {
                        if (!a.isLocked && _selectedScooterId == scooter.id) {
                          setState(() => _selectedScooterId = null);
                        }
                        state.toggleLockAssignment(a.officerId);
                      },
                      child: Tooltip(
                        message: a.isLocked
                            ? '已鎖定（自動與手動皆不會換車，點此解鎖）'
                            : '鎖定此配對（防止自動配車與手動誤換）',
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            a.isLocked ? Icons.lock : Icons.lock_open_outlined,
                            size: 16,
                            color: a.isLocked
                                ? const Color(0xFF2563EB)
                                : Colors.grey.shade400,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: a.isLocked
                          ? () => _showLockedHint(context, officer.name)
                          : () => _openSwapScooterDialog(context, state, a),
                      child: Tooltip(
                        message: a.isLocked ? '已鎖定（請先解鎖再換車）' : '開啟清單換車',
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            Icons.swap_horiz,
                            size: 16,
                            color: a.isLocked
                                ? Colors.grey.shade300
                                : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Tooltip(
                  message: area.routes.isEmpty
                      ? '[${area.code}] ${area.name}'
                      : '[${area.code}] ${area.name}（共 ${area.routeCount} 條路）\n${area.routesSummary}',
                  child: Text(
                    '[${area.code}] ${area.name}${area.routeCount > 0 ? ' (${area.routeCount}條路)' : ''} · 估 ${a.estimatedDailyKm.toStringAsFixed(1)}km',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                  ),
                ),
                const SizedBox(height: 8),
                // Scooter Capsule (Draggable only when unlocked)
                if (a.isLocked)
                  GestureDetector(
                    onTap: () => _showLockedHint(context, officer.name),
                    child: pillContent,
                  )
                else
                  Draggable<String>(
                    data: scooter.id,
                    feedback: Material(
                      elevation: 8,
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 224,
                        child: _buildScooterPillContent(
                          scooter: scooter,
                          accent: accent,
                          remainingKm: remainingKm,
                          isOverQuota: isOverQuota,
                          config: config,
                          isSelected: true,
                          isLocked: false,
                          interactiveBattery: false,
                        ),
                      ),
                    ),
                    childWhenDragging: Opacity(
                      opacity: 0.32,
                      child: _buildScooterPillContent(
                        scooter: scooter,
                        accent: accent,
                        remainingKm: remainingKm,
                        isOverQuota: isOverQuota,
                        config: config,
                        isSelected: false,
                        isLocked: false,
                        interactiveBattery: false,
                      ),
                    ),
                    child: GestureDetector(
                      onTap: () => _handleScooterPillTap(
                        context,
                        state,
                        scooterId: scooter.id,
                        targetOfficerId: a.officerId,
                      ),
                      child: pillContent,
                    ),
                  ),
                if (a.hasWarning) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: Text(
                      '⚠ ${a.warnings.join('；')}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildScooterPillContent({
    required Scooter scooter,
    required Color accent,
    required int remainingKm,
    required bool isOverQuota,
    required DispatchRuleConfig config,
    required bool isSelected,
    required bool isLocked,
    required bool interactiveBattery,
    ValueChanged<int>? onBatteryChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isSelected ? const Color(0xFF1A56DB) : Colors.grey.shade200,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: accent, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(9, 7, 8, 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            scooter.plateNumber,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          scooter.modelType.shortLabel,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isOverQuota ? '超 ${-remainingKm}km' : '剩 ${remainingKm}km',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isOverQuota
                          ? const Color(0xFFDC2626)
                          : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Expanded(
                    child: scooter.modelType.isCompanyBattery
                        ? const Align(
                            alignment: Alignment.centerLeft,
                            child: CompanyBatteryTag(compact: true),
                          )
                        : BatteryBarsIndicator(
                            bars: scooter.batteryBars,
                            isRestrictedModel: scooter.modelType.isSwapRestricted,
                            lowThreshold: config.restrictedLowBatteryThreshold,
                            onChanged:
                                interactiveBattery ? onBatteryChanged : null,
                          ),
                  ),
                  if (isLocked)
                    const Icon(
                      Icons.lock_outline,
                      size: 14,
                      color: Color(0xFF2563EB),
                    )
                  else
                    Icon(
                      Icons.drag_indicator,
                      size: 15,
                      color: Colors.grey.shade400,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStandbyPanel(
    BuildContext context,
    AppState state,
    List<Scooter> standby,
  ) {
    final config = state.ruleConfig;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.garage_outlined,
                size: 17,
                color: Color(0xFF1A56DB),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '今日備用輪休車 (${standby.length})',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '拖曳上場',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (standby.isEmpty)
            Text(
              '今日全部可用公司車均已出勤。',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in standby)
                  _buildStandbyCard(context, state, v, config),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildStandbyCard(
    BuildContext context,
    AppState state,
    Scooter v,
    DispatchRuleConfig config,
  ) {
    final accent = _modelAccent(v.modelType);
    final isSelected = _selectedScooterId == v.id;

    Widget cardBody({required bool dragging}) {
      return Container(
        width: 244,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? const Color(0xFF1A56DB) : Colors.grey.shade200,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: accent, width: 4)),
            ),
            padding: const EdgeInsets.fromLTRB(9, 7, 8, 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              v.plateNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            v.modelType.shortLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${v.monthlyMileageKm.toStringAsFixed(0)}km',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: v.modelType.isCompanyBattery
                          ? const Align(
                              alignment: Alignment.centerLeft,
                              child: CompanyBatteryTag(compact: true),
                            )
                          : BatteryBarsIndicator(
                              bars: v.batteryBars,
                              isRestrictedModel: v.modelType.isSwapRestricted,
                              lowThreshold: config.restrictedLowBatteryThreshold,
                              onChanged: dragging
                                  ? null
                                  : (bars) =>
                                      state.updateScooterBattery(v.id, bars),
                            ),
                    ),
                    Text(
                      isSelected ? '已選取' : '拖曳替換',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? const Color(0xFF1A56DB)
                            : Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Draggable<String>(
      data: v.id,
      feedback: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(9),
        child: cardBody(dragging: true),
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: cardBody(dragging: true),
      ),
      child: GestureDetector(
        onTap: () => _handleScooterPillTap(
          context,
          state,
          scooterId: v.id,
        ),
        child: cardBody(dragging: false),
      ),
    );
  }

  Widget _buildOwnScooterPanel(List<DispatchSlot> ownSlots) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.electric_scooter_outlined,
                size: 17,
                color: Color(0xFF0F766E),
              ),
              const SizedBox(width: 6),
              Text(
                '自備電動車出勤 (${ownSlots.length})',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (ownSlots.isEmpty)
            Text(
              '今日無自備車出勤人員。',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            )
          else
            Column(
              children: [
                for (final slot in ownSlots)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${slot.officer.name} (${slot.officer.employeeNo})',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F7F2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                '免配公司車',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '[${slot.area.code}] ${slot.area.name} (${slot.area.distanceFromCompanyKm.toStringAsFixed(1)}km)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildZonesBoard(
    BuildContext context,
    AppState state,
    DispatchRuleConfig config,
    List<DispatchAssignment> filtered, {
    required double availableWidth,
  }) {
    final maxNear = config.restrictedLowBatteryMaxDistanceKm;
    final nearList = <DispatchAssignment>[];
    final midList = <DispatchAssignment>[];
    final farList = <DispatchAssignment>[];

    for (final a in filtered) {
      final area = state.areaById(a.areaId);
      if (area == null) continue;
      if (area.distanceFromCompanyKm <= maxNear) {
        nearList.add(a);
      } else if (area.distanceFromCompanyKm <= 6.0) {
        midList.add(a);
      } else {
        farList.add(a);
      }
    }

    final zones = [
      (
        title: '近距安全區（≤ ${maxNear.toStringAsFixed(1)} km · 低電 GO 安全區）',
        color: const Color(0xFF16A34A),
        items: nearList,
      ),
      (
        title: '中距區（${(maxNear + 0.1).toStringAsFixed(1)} – 6.0 km）',
        color: const Color(0xFFD97706),
        items: midList,
      ),
      (
        title: '遠距區（> 6.0 km · 敦煌路方向）',
        color: const Color(0xFFDC2626),
        items: farList,
      ),
    ];

    final innerWidth = (availableWidth - 28).clamp(240.0, 2400.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final z in zones) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: z.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        z.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${z.items.length} 組出勤',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                if (z.items.isEmpty)
                  Text(
                    '此距離分區目前無配車紀錄',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                  )
                else
                  _buildTileGrid(
                    context,
                    state,
                    z.items,
                    availableWidth: innerWidth,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        _buildStandbyPanel(context, state, state.standbyScooters),
      ],
    );
  }

  Widget _buildMorningBoard(
    BuildContext context,
    AppState state,
    DispatchRuleConfig config,
    List<DispatchAssignment> filtered, {
    required double availableWidth,
  }) {
    final pickedSet = state.pickedKeyOfficerIdsForSelectedDay;
    final totalCount = state.assignments.length;
    final pickedCount = state.assignments
        .where((a) => pickedSet.contains(a.officerId))
        .length;
    final progress = totalCount == 0 ? 0.0 : pickedCount / totalCount;

    const modelOrder = [
      ScooterModelType.modelGo,
      ScooterModelType.modelE,
      ScooterModelType.modelHong,
      ScooterModelType.modelHua,
    ];

    const spacing = 12.0;
    final int cols;
    if (availableWidth >= 1040) {
      cols = 4;
    } else if (availableWidth >= 620) {
      cols = 2;
    } else {
      cols = 1;
    }
    final colWidth =
        ((availableWidth - spacing * (cols - 1)) / cols).clamp(240.0, 900.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top morning key-pickup progress bar
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.vpn_key,
                        size: 18,
                        color: Color(0xFF1A56DB),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '早上 ${config.departTime} ${config.companyAddress}發鑰匙進度：已領車出發 $pickedCount / $totalCount 人',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (pickedCount > 0)
                        TextButton.icon(
                          onPressed: state.clearPickedKeysForSelectedDay,
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.refresh, size: 15),
                          label: const Text('重置打勾'),
                        ),
                      FilledButton.icon(
                        onPressed: () =>
                            _openLineAnnouncementDialog(context, state),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.content_copy, size: 15),
                        label: const Text('產生 LINE 群組公告'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 7,
                  backgroundColor: Colors.grey.shade200,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    pickedCount == totalCount && totalCount > 0
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF1A56DB),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 4 Model Columns
        Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final modelType in modelOrder)
              SizedBox(
                width: cols == 1 ? availableWidth : colWidth,
                child: _buildMorningModelColumn(
                  state: state,
                  config: config,
                  modelType: modelType,
                  items: filtered
                      .where(
                        (a) => state.scooterById(a.scooterId)?.modelType == modelType,
                      )
                      .toList(),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _buildOwnScooterPanel(state.ownScooterSlotsForSelectedDay),
      ],
    );
  }

  Widget _buildMorningModelColumn({
    required AppState state,
    required DispatchRuleConfig config,
    required ScooterModelType modelType,
    required List<DispatchAssignment> items,
  }) {
    final accent = _modelAccent(modelType);
    items.sort((a, b) {
      final pa = state.scooterById(a.scooterId)?.plateNumber ?? '';
      final pb = state.scooterById(b.scooterId)?.plateNumber ?? '';
      return pa.compareTo(pb);
    });

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${modelType.shortLabel} 領車區 (${items.length})',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _modelSwapNote(modelType),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 14),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '無符合條件的配車',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  )
                else
                  Column(
                    children: [
                      for (final a in items)
                        _buildMorningKeyButton(state, config, a),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMorningKeyButton(
    AppState state,
    DispatchRuleConfig config,
    DispatchAssignment a,
  ) {
    final officer = state.officerById(a.officerId);
    final area = state.areaById(a.areaId);
    final scooter = state.scooterById(a.scooterId);
    if (officer == null || area == null || scooter == null) {
      return const SizedBox.shrink();
    }

    final isPicked = state.isKeyPickedForSelectedDay(a.officerId);

    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: isPicked
            ? const Color(0xFFE8F1FD)
            : a.hasWarning
                ? const Color(0xFFFEF2F2)
                : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => state.toggleKeyPickedForSelectedDay(a.officerId),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isPicked
                    ? const Color(0xFF1A56DB)
                    : a.hasWarning
                        ? const Color(0xFFDC2626)
                        : Colors.grey.shade200,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isPicked
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: isPicked
                          ? const Color(0xFF1A56DB)
                          : Colors.grey.shade400,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        scooter.plateNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          decoration:
                              isPicked ? TextDecoration.lineThrough : null,
                          color: isPicked
                              ? const Color(0xFF1E40AF)
                              : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        officer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                        fontWeight: FontWeight.w800,
                          color: isPicked
                              ? const Color(0xFF1E40AF)
                              : const Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '[${area.code}] ${area.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!scooter.modelType.isCompanyBattery)
                      Text(
                        '${scooter.batteryBars}/5格',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: scooter.batteryBars <= 2
                              ? const Color(0xFFDC2626)
                              : scooter.batteryBars <=
                                          config.restrictedLowBatteryThreshold &&
                                      scooter.modelType.isSwapRestricted
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF16A34A),
                        ),
                      )
                    else
                      const Text(
                        '公司充飽',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F766E),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, _DispatchFilter value) {
    return SelectablePill(
      label: label,
      selected: _filter == value,
      onTap: () => setState(() => _filter = value),
    );
  }

  String _buildLineAnnouncementText(AppState state) {
    final config = state.ruleConfig;
    final lines = <String>[
      '【${config.companyAddress} ${state.selectedDateIso} (${state.selectedDayLabel}) 配車名單】',
      '出發時間：${config.departTime}（${config.ticketStartTime} 開始開單）',
      '',
    ];

    const modelOrder = [
      ScooterModelType.modelGo,
      ScooterModelType.modelE,
      ScooterModelType.modelHong,
      ScooterModelType.modelHua,
    ];

    for (final modelType in modelOrder) {
      final items = state.assignments
          .where((a) => state.scooterById(a.scooterId)?.modelType == modelType)
          .toList()
        ..sort((a, b) {
          final pa = state.scooterById(a.scooterId)?.plateNumber ?? '';
          final pb = state.scooterById(b.scooterId)?.plateNumber ?? '';
          return pa.compareTo(pb);
        });
      if (items.isEmpty) continue;
      lines.add(
        '■ ${modelType.shortLabel}（${_modelSwapNote(modelType)}）(${items.length} 台)：',
      );
      for (final a in items) {
        final officer = state.officerById(a.officerId);
        final area = state.areaById(a.areaId);
        final scooter = state.scooterById(a.scooterId);
        if (officer == null || area == null || scooter == null) continue;
        final bat = modelType.isCompanyBattery ? '' : ' [${scooter.batteryBars}/5格]';
        lines.add(
          '  ${scooter.plateNumber}$bat → ${officer.name}（[${area.code}] ${area.name}）',
        );
      }
      lines.add('');
    }

    final ownSlots = state.ownScooterSlotsForSelectedDay;
    if (ownSlots.isNotEmpty) {
      lines.add('■ 自備電動車（${ownSlots.length} 人）：');
      for (final slot in ownSlots) {
        lines.add(
          '  ${slot.officer.name}（[${slot.area.code}] ${slot.area.name}）',
        );
      }
    }

    return lines.join('\n').trimRight();
  }

  Future<void> _openLineAnnouncementDialog(
    BuildContext context,
    AppState state,
  ) async {
    final text = _buildLineAnnouncementText(state);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.campaign_outlined, color: Color(0xFF1A56DB)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'LINE 群組配車公告',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 520,
          height: 420,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                text,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('關閉'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('已複製配車名單，可直接貼到公司 LINE 群組！'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('一鍵複製全部文字'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDateFromCalendar(BuildContext context, AppState state) async {
    final current = WeekDateUtils.dateForWeekDay(
      state.selectedWeekStartIso,
      state.selectedDayIndex,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      helpText: '選擇排車日期（可點左上年份切換年／月）',
      cancelText: '取消',
      confirmText: '跳轉到此日',
    );
    if (picked != null) {
      setState(() => _selectedScooterId = null);
      state.setSelectedDate(picked);
    }
  }

  Future<void> _openSwapScooterDialog(
    BuildContext context,
    AppState state,
    DispatchAssignment current,
  ) async {
    final officer = state.officerById(current.officerId);
    final area = state.areaById(current.areaId);
    if (officer == null || area == null) return;

    final selectedScooterId = await showDialog<String>(
      context: context,
      builder: (_) => _SwapScooterDialog(
        currentAssignment: current,
        officerName: officer.name,
        areaName: area.name,
        areaDistanceKm: area.distanceFromCompanyKm,
      ),
    );

    if (selectedScooterId != null && context.mounted) {
      _performScooterAssign(context, state, current.officerId, selectedScooterId);
    }
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            sub,
            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SwapScooterDialog extends StatefulWidget {
  const _SwapScooterDialog({
    required this.currentAssignment,
    required this.officerName,
    required this.areaName,
    required this.areaDistanceKm,
  });

  final DispatchAssignment currentAssignment;
  final String officerName;
  final String areaName;
  final double areaDistanceKm;

  @override
  State<_SwapScooterDialog> createState() => _SwapScooterDialogState();
}

class _SwapScooterDialogState extends State<_SwapScooterDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final config = state.ruleConfig;
    final assignedOwnerByScooter = {
      for (final a in state.assignments)
        a.scooterId: state.officerById(a.officerId)?.name ?? '',
    };
    final lockedScooterIds = {
      for (final a in state.assignments)
        if (a.isLocked) a.scooterId,
    };

    final candidates = state.scooters.where((s) {
      if (s.status != ScooterStatus.available) return false;
      if (s.id == widget.currentAssignment.scooterId) return false;
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        final owner = (assignedOwnerByScooter[s.id] ?? '').toLowerCase();
        return s.plateNumber.toLowerCase().contains(q) ||
            s.modelType.label.toLowerCase().contains(q) ||
            owner.contains(q);
      }
      return true;
    }).toList();

    return AlertDialog(
      title: Text('為 ${widget.officerName} 手動換車'),
      content: SizedBox(
        width: 480,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '目標路段：${widget.areaName}（距${config.companyAddress} ${widget.areaDistanceKm.toStringAsFixed(1)} km）· 若選擇已分配車輛將自動互換',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 10),
            TextField(
              decoration: const InputDecoration(
                hintText: '搜尋車牌、車型或目前配車人員...',
                prefixIcon: Icon(Icons.search, size: 18),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: candidates.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final s = candidates[index];
                  final ownerName = assignedOwnerByScooter[s.id];
                  final isLockedOwner = lockedScooterIds.contains(s.id);
                  final violatesBattery = s.modelType.isSwapRestricted &&
                      s.batteryBars <= config.restrictedLowBatteryThreshold &&
                      widget.areaDistanceKm >
                          config.restrictedLowBatteryMaxDistanceKm;

                  return ListTile(
                    dense: true,
                    enabled: !isLockedOwner,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    title: Row(
                      children: [
                        Text(
                          s.plateNumber,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 6),
                        ModelBadge(modelType: s.modelType, compact: true),
                        if (isLockedOwner) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.lock,
                            size: 13,
                            color: Color(0xFF2563EB),
                          ),
                          const SizedBox(width: 2),
                          const Text(
                            '已鎖定',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF2563EB),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ] else if (violatesBattery) ...[
                          const SizedBox(width: 6),
                          const Text(
                            '低電超距',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFFDC2626),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (s.modelType.isCompanyBattery)
                            const CompanyBatteryTag(compact: true)
                          else
                            BatteryBarsIndicator(
                              bars: s.batteryBars,
                              isRestrictedModel: s.modelType.isSwapRestricted,
                              lowThreshold: config.restrictedLowBatteryThreshold,
                            ),
                          Text(
                            '本月 ${s.monthlyMileageKm.toStringAsFixed(0)}/${config.monthlyQuotaKm.toStringAsFixed(0)}km',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          Text(
                            ownerName == null || ownerName.isEmpty
                                ? '目前備用'
                                : isLockedOwner
                                    ? '$ownerName 已鎖定（無法互換）'
                                    : '與 $ownerName 互換',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: isLockedOwner
                                  ? const Color(0xFF2563EB)
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    onTap: isLockedOwner
                        ? null
                        : () => Navigator.of(context).pop(s.id),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
      ],
    );
  }
}
