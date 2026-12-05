import 'package:flutter/material.dart';

import '../../../core/models/dispatch_models.dart';
import '../../../core/models/history_models.dart';
import '../../../core/models/scooter.dart';
import '../../../core/services/app_state.dart';
import '../../../core/services/mock_data_seed.dart';
import '../../../core/widgets/status_widgets.dart';
import 'dispatch_rules_dialog.dart';
import 'end_of_day_sheet.dart';

enum _DispatchFilter { all, restricted, lowBattery, warnings, locked }

class DispatchPage extends StatefulWidget {
  const DispatchPage({super.key});

  @override
  State<DispatchPage> createState() => _DispatchPageState();
}

class _DispatchPageState extends State<DispatchPage> {
  _DispatchFilter _filter = _DispatchFilter.all;
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final config = state.ruleConfig;

    final filtered = state.assignments.where((a) {
      final officer = state.officerById(a.officerId);
      final area = state.areaById(a.areaId);
      final scooter = state.scooterById(a.scooterId);
      if (officer == null || area == null || scooter == null) return false;

      if (_filter == _DispatchFilter.restricted && !scooter.modelType.isSwapRestricted) {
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

      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final match = officer.name.toLowerCase().contains(q) ||
            officer.employeeNo.toLowerCase().contains(q) ||
            area.name.toLowerCase().contains(q) ||
            area.code.toLowerCase().contains(q) ||
            scooter.plateNumber.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;
        return Column(
          children: [
            _buildTopControlArea(
              context,
              state,
              config,
              isDesktop,
              constraints.maxWidth,
            ),
            const Divider(height: 1),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('目前篩選條件下尚無配車紀錄'))
                  : isDesktop
                      ? _buildDesktopTable(context, state, filtered)
                      : ListView.separated(
                          padding: const EdgeInsets.all(12),
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            return _AssignmentCard(
                              assignment: filtered[index],
                              onSwapTap: () =>
                                  _openSwapScooterDialog(context, state, filtered[index]),
                            );
                          },
                        ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTopControlArea(
    BuildContext context,
    AppState state,
    DispatchRuleConfig config,
    bool isDesktop,
    double maxWidth,
  ) {
    final now = DateTime.now();
    final todayIso = WeekDateUtils.toIsoDate(now);
    final isViewingToday = state.selectedDateIso == todayIso;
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
        sub: state.warningAssignmentCount == 0 ? '全部合規' : '請點擊換車處理',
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

    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 20 : 14,
        10,
        isDesktop ? 20 : 14,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Week selector + Weekday selector + Primary Action Buttons
          if (isDesktop)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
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
                        onPressed: () => state.shiftSelectedWeek(-1),
                        icon: const Icon(Icons.chevron_left, size: 18),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _pickDateFromCalendar(context, state),
                        child: Tooltip(
                          message: '點擊開啟日曆選擇年／月／日',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 16,
                                  color: Color(0xFF1A56DB),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  '${WeekDateUtils.parseIsoDate(state.selectedWeekStartIso).year}/${WeekDateUtils.shortMonthDay(WeekDateUtils.parseIsoDate(state.selectedWeekStartIso))}–${WeekDateUtils.shortMonthDay(WeekDateUtils.dateForWeekDay(state.selectedWeekStartIso, 6))} (${WeekDateUtils.relativeWeekBadge(state.selectedWeekStartIso, DateTime.now())})',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(Icons.arrow_drop_down, size: 17),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '下一週',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => state.shiftSelectedWeek(1),
                        icon: const Icon(Icons.chevron_right, size: 18),
                      ),
                    ],
                  ),
                ),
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
                    onTap: () => state.setSelectedDay(i),
                  ),
                _buildActionButtons(context, state, config),
              ],
            )
          else ...[
            Row(
              children: [
                IconButton(
                  tooltip: '上一週',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => state.shiftSelectedWeek(-1),
                  icon: const Icon(Icons.chevron_left, size: 18),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _pickDateFromCalendar(context, state),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_month_outlined,
                          size: 16,
                          color: Color(0xFF1A56DB),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${WeekDateUtils.formatWeekRange(state.selectedWeekStartIso)} · ${WeekDateUtils.relativeWeekBadge(state.selectedWeekStartIso, DateTime.now())}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '下一週',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => state.shiftSelectedWeek(1),
                  icon: const Icon(Icons.chevron_right, size: 18),
                ),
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
                      onTap: () => state.setSelectedDay(i),
                    ),
                  );
                }),
              ),
            ),
          ],
          const SizedBox(height: 10),
          // KPI Row
          if (maxWidth >= 600)
            Row(
              children: [
                for (var i = 0; i < kpis.length; i++) ...[
                  Expanded(child: kpis[i]),
                  if (i != kpis.length - 1) const SizedBox(width: 8),
                ],
              ],
            )
          else
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.05,
              children: kpis,
            ),
          if (!isDesktop) ...[
            const SizedBox(height: 10),
            _buildActionButtons(context, state, config),
          ],
          const SizedBox(height: 10),
          // Search & Filter Toolbar
          if (isDesktop)
            Row(
              children: [
                SizedBox(
                  width: 300,
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: '搜尋人員、路段、車牌...',
                      prefixIcon: Icon(Icons.search, size: 18),
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildFilterChip(
                          '全部 (${state.assignments.length})',
                          _DispatchFilter.all,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip('GO 新車型', _DispatchFilter.restricted),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          '低電 ≤${config.restrictedLowBatteryThreshold}格',
                          _DispatchFilter.lowBattery,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip(
                          '警示 (${state.warningAssignmentCount})',
                          _DispatchFilter.warnings,
                        ),
                        const SizedBox(width: 6),
                        _buildFilterChip('已鎖定', _DispatchFilter.locked),
                      ],
                    ),
                  ),
                ),
                Text(
                  '自備車出勤 $ownCount 人（免配公司車）· 表格內可直接點格改電量',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
              ],
            )
          else ...[
            TextField(
              decoration: const InputDecoration(
                hintText: '搜尋人員、路段、車牌...',
                prefixIcon: Icon(Icons.search, size: 18),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip(
                    '全部 (${state.assignments.length})',
                    _DispatchFilter.all,
                  ),
                  const SizedBox(width: 6),
                  _buildFilterChip('GO 新車型', _DispatchFilter.restricted),
                  const SizedBox(width: 6),
                  _buildFilterChip(
                    '低電 ≤${config.restrictedLowBatteryThreshold}格',
                    _DispatchFilter.lowBattery,
                  ),
                  const SizedBox(width: 6),
                  _buildFilterChip(
                    '警示 (${state.warningAssignmentCount})',
                    _DispatchFilter.warnings,
                  ),
                  const SizedBox(width: 6),
                  _buildFilterChip('已鎖定', _DispatchFilter.locked),
                ],
              ),
            ),
          ],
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
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FilledButton.icon(
          onPressed: () {
            state.runAutoDispatch(keepLocks: true);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '已完成 ${state.selectedDayLabel} 智慧配車：共配對 ${state.assignments.length} 組，衝突 ${state.warningAssignmentCount} 筆',
                ),
                duration: const Duration(seconds: 2),
              ),
            );
          },
          icon: const Icon(Icons.auto_awesome, size: 17),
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
          icon: const Icon(Icons.fact_check_outlined, size: 17),
          label: const Text('收班錄里程電量'),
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
          icon: const Icon(Icons.tune, size: 17),
          label: const Text('規則設定'),
        ),
      ],
    );
  }

  Widget _buildDesktopTable(
    BuildContext context,
    AppState state,
    List<DispatchAssignment> rows,
  ) {
    final config = state.ruleConfig;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            // Sticky Header Row
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
              ),
              child: const Row(
                children: [
                  Expanded(
                    flex: 15,
                    child: Text('開單員 / 習慣', style: _thStyle),
                  ),
                  Expanded(
                    flex: 20,
                    child: Text('排定路段與距離', style: _thStyle),
                  ),
                  Expanded(
                    flex: 8,
                    child: Text('預估日里程', style: _thStyle),
                  ),
                  Expanded(
                    flex: 17,
                    child: Text('配發機車 / 車型', style: _thStyle),
                  ),
                  Expanded(
                    flex: 13,
                    child: Text('電量（可點調）', style: _thStyle),
                  ),
                  Expanded(
                    flex: 17,
                    child: Text('本月進度 / 1,600km', style: _thStyle),
                  ),
                  Expanded(
                    flex: 18,
                    child: Text('配車理由 / 警示', style: _thStyle),
                  ),
                  SizedBox(
                    width: 96,
                    child: Text('操作', style: _thStyle, textAlign: TextAlign.right),
                  ),
                ],
              ),
            ),
            // Table Body
            Expanded(
              child: ListView.separated(
                itemCount: rows.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final a = rows[index];
                  final officer = state.officerById(a.officerId);
                  final area = state.areaById(a.areaId);
                  final scooter = state.scooterById(a.scooterId);
                  if (officer == null || area == null || scooter == null) {
                    return const SizedBox.shrink();
                  }

                  final bgColor = a.hasWarning
                      ? const Color(0xFFFEF2F2)
                      : a.isLocked
                          ? const Color(0xFFEFF6FF)
                          : (index.isEven ? Colors.white : const Color(0xFFFAFCFF));

                  return Container(
                    color: bgColor,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Row(
                      children: [
                        // Officer
                        Expanded(
                          flex: 15,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${officer.name} (${officer.employeeNo})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${officer.habitLabel} ${officer.mileageFactor.toStringAsFixed(2)}x',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        // Area
                        Expanded(
                          flex: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '[${area.code}] ${area.name}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  DistanceBadge(
                                    area: area,
                                    restrictedMaxKm:
                                        config.restrictedLowBatteryMaxDistanceKm,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    area.district,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // Est daily km
                        Expanded(
                          flex: 8,
                          child: Text(
                            '${a.estimatedDailyKm.toStringAsFixed(1)} km',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        // Scooter plate + model
                        Expanded(
                          flex: 17,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                scooter.plateNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: Color(0xFF1A56DB),
                                ),
                              ),
                              const SizedBox(height: 3),
                              ModelBadge(modelType: scooter.modelType, compact: false),
                            ],
                          ),
                        ),
                        // Interactive Battery Bars (hidden for 中華 company-charged)
                        Expanded(
                          flex: 13,
                          child: scooter.modelType.isCompanyBattery
                              ? const Align(
                                  alignment: Alignment.centerLeft,
                                  child: CompanyBatteryTag(compact: true),
                                )
                              : BatteryBarsIndicator(
                                  bars: scooter.batteryBars,
                                  isRestrictedModel: scooter.modelType.isSwapRestricted,
                                  lowThreshold: config.restrictedLowBatteryThreshold,
                                  onChanged: (bars) =>
                                      state.updateScooterBattery(scooter.id, bars),
                                ),
                        ),
                        // Monthly Progress Bar
                        Expanded(
                          flex: 17,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: MileageProgressBar(
                              currentKm: scooter.monthlyMileageKm,
                              projectedKm: a.projectedMonthlyKm,
                              quotaKm: config.monthlyQuotaKm,
                            ),
                          ),
                        ),
                        // Match reason / warnings
                        Expanded(
                          flex: 18,
                          child: a.hasWarning
                              ? Text(
                                  '⚠ ${a.warnings.join('；')}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: Color(0xFFB91C1C),
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              : Text(
                                  a.matchReason,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                        ),
                        // Actions
                        SizedBox(
                          width: 96,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                tooltip: a.isLocked ? '取消鎖定' : '鎖定此配對',
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    state.toggleLockAssignment(a.officerId),
                                icon: Icon(
                                  a.isLocked ? Icons.lock : Icons.lock_open_outlined,
                                  size: 17,
                                  color: a.isLocked
                                      ? const Color(0xFF2563EB)
                                      : Colors.grey.shade500,
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    _openSwapScooterDialog(context, state, a),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(horizontal: 6),
                                  minimumSize: const Size(44, 30),
                                ),
                                child: const Text('換車', style: TextStyle(fontSize: 12.5)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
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

    if (selectedScooterId != null) {
      state.manualAssignScooter(current.officerId, selectedScooterId);
    }
  }
}

const TextStyle _thStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: Color(0xFF475569),
);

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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
              fontSize: 15.5,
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

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({
    required this.assignment,
    required this.onSwapTap,
  });

  final DispatchAssignment assignment;
  final VoidCallback onSwapTap;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final officer = state.officerById(assignment.officerId);
    final area = state.areaById(assignment.areaId);
    final scooter = state.scooterById(assignment.scooterId);
    if (officer == null || area == null || scooter == null) {
      return const SizedBox.shrink();
    }

    final config = state.ruleConfig;
    final hasWarning = assignment.hasWarning;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: hasWarning
              ? const Color(0xFFEF4444)
              : assignment.isLocked
                  ? const Color(0xFF2563EB)
                  : Colors.grey.shade200,
          width: hasWarning || assignment.isLocked ? 1.4 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${officer.name} (${officer.employeeNo})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${officer.habitLabel} ${officer.mileageFactor.toStringAsFixed(2)}x',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                        ),
                      ),
                      DistanceBadge(
                        area: area,
                        restrictedMaxKm: config.restrictedLowBatteryMaxDistanceKm,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: assignment.isLocked ? '取消鎖定' : '鎖定此配對',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => state.toggleLockAssignment(assignment.officerId),
                  icon: Icon(
                    assignment.isLocked ? Icons.lock : Icons.lock_open_outlined,
                    size: 19,
                    color: assignment.isLocked ? const Color(0xFF2563EB) : Colors.grey,
                  ),
                ),
                TextButton.icon(
                  onPressed: onSwapTap,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  icon: const Icon(Icons.swap_horiz, size: 17),
                  label: const Text('換車'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '區域：[${area.code}] ${area.name}（${area.district}）· 預計今日騎行 ${assignment.estimatedDailyKm.toStringAsFixed(1)} km',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade800),
            ),
            const Divider(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.two_wheeler, size: 18, color: Color(0xFF1A56DB)),
                    const SizedBox(width: 5),
                    Text(
                      scooter.plateNumber,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
                ModelBadge(modelType: scooter.modelType),
                if (scooter.modelType.isCompanyBattery)
                  const CompanyBatteryTag(compact: true)
                else
                  BatteryBarsIndicator(
                    bars: scooter.batteryBars,
                    isRestrictedModel: scooter.modelType.isSwapRestricted,
                    lowThreshold: config.restrictedLowBatteryThreshold,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            MileageProgressBar(
              currentKm: scooter.monthlyMileageKm,
              projectedKm: assignment.projectedMonthlyKm,
              quotaKm: config.monthlyQuotaKm,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.info_outline, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    assignment.matchReason,
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                  ),
                ),
              ],
            ),
            if (hasWarning) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: assignment.warnings
                      .map(
                        (w) => Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: Color(0xFFDC2626),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                w,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFB91C1C),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ],
        ),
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
              '目標路段：${widget.areaName}（距公司 ${widget.areaDistanceKm.toStringAsFixed(1)} km）· 若選擇已分配車輛將自動互換',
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
                  final violatesBattery = s.modelType.isSwapRestricted &&
                      s.batteryBars <= config.restrictedLowBatteryThreshold &&
                      widget.areaDistanceKm > config.restrictedLowBatteryMaxDistanceKm;

                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    title: Row(
                      children: [
                        Text(
                          s.plateNumber,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(width: 6),
                        ModelBadge(modelType: s.modelType, compact: true),
                        if (violatesBattery) ...[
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
                                ? '目前閒置'
                                : '與 $ownerName 互換',
                            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    onTap: () => Navigator.of(context).pop(s.id),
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
