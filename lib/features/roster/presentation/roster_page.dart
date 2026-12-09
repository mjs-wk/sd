import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/models/history_models.dart';
import '../../../core/models/officer.dart';
import '../../../core/models/patrol_area.dart';
import '../../../core/services/app_state.dart';
import '../../../core/services/mock_data_seed.dart';
import '../../../core/widgets/status_widgets.dart';

class RosterPage extends StatefulWidget {
  const RosterPage({super.key});

  @override
  State<RosterPage> createState() => _RosterPageState();
}

class _RosterPageState extends State<RosterPage> {
  int _subTabIndex = 0; // 0 = 多週 7 天排班, 1 = 區域路段庫
  String? _viewingWeekStartIso;
  int _viewingDayIndex = 0;
  String _search = '';
  String _catalogFilter = 'all'; // 'all' | 'near' | 'mid' | 'far' | zone name
  final Set<String> _expandedAreaIds = {};

  String _activeWeekIso(AppState state) {
    _viewingWeekStartIso ??= state.selectedWeekStartIso;
    return _viewingWeekStartIso!;
  }

  Color _distanceAccent(double distKm, double nearMaxKm) {
    if (distKm <= nearMaxKm) return const Color(0xFF16A34A);
    if (distKm <= 6.0) return const Color(0xFFD97706);
    return const Color(0xFFDC2626);
  }

  Future<void> _pickWeekFromCalendar(
    BuildContext context,
    String currentWeekIso,
  ) async {
    final initial =
        WeekDateUtils.dateForWeekDay(currentWeekIso, _viewingDayIndex);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      helpText: '選擇排班日期（可點左上年份切換年／月）',
      cancelText: '取消',
      confirmText: '跳轉到此週',
    );
    if (picked != null) {
      setState(() {
        _viewingWeekStartIso =
            WeekDateUtils.toIsoDate(WeekDateUtils.activeWorkWeekMonday(picked));
        _viewingDayIndex = (picked.weekday - 1).clamp(0, 6);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final weekIso = _activeWeekIso(state);
    final now = DateTime.now();
    final baseMonIso =
        WeekDateUtils.toIsoDate(WeekDateUtils.activeWorkWeekMonday(now));
    final prevMonIso = WeekDateUtils.shiftWeek(baseMonIso, -1);
    final nextMonIso = WeekDateUtils.shiftWeek(baseMonIso, 1);
    final next2MonIso = WeekDateUtils.shiftWeek(baseMonIso, 2);
    final weekBadge = WeekDateUtils.relativeWeekBadge(weekIso, now);
    final hasWeekData = state.hasRosterForWeek(weekIso);
    final districts = <String>{
      ...PatrolArea.nanxiZones,
      for (final a in state.areas)
        if (!PatrolArea.nanxiZones.contains(a.district) &&
            a.district.trim().isNotEmpty)
          a.district,
    }.toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 900;

        final subTabGroup = Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SelectablePill(
              label: isDesktop ? '多週 7 天矩陣排班表' : '多週 7 天排班',
              icon: Icons.calendar_view_week,
              selected: _subTabIndex == 0,
              onTap: () => setState(() => _subTabIndex = 0),
            ),
            SelectablePill(
              label: '區域路段庫 (${state.areas.length})',
              icon: Icons.map_outlined,
              selected: _subTabIndex == 1,
              onTap: () => setState(() => _subTabIndex = 1),
            ),
          ],
        );

        final weekGroup = Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                    onPressed: () => setState(
                      () => _viewingWeekStartIso =
                          WeekDateUtils.shiftWeek(weekIso, -1),
                    ),
                    icon: const Icon(Icons.chevron_left, size: 19),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _pickWeekFromCalendar(context, weekIso),
                    child: Tooltip(
                      message: '點擊開啟日曆選擇年／月／日',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 5,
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
                              WeekDateUtils.formatWeekRange(weekIso),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDBEAFE),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                weekBadge,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ),
                            const Icon(Icons.arrow_drop_down, size: 17),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '下一週',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(
                      () => _viewingWeekStartIso =
                          WeekDateUtils.shiftWeek(weekIso, 1),
                    ),
                    icon: const Icon(Icons.chevron_right, size: 19),
                  ),
                ],
              ),
            ),
            SelectablePill(
              label: '上週',
              selected: weekIso == prevMonIso,
              onTap: () => setState(() => _viewingWeekStartIso = prevMonIso),
            ),
            SelectablePill(
              label: '回本週',
              icon: Icons.today,
              selected: weekIso == baseMonIso,
              onTap: () => setState(() {
                _viewingWeekStartIso = baseMonIso;
                _viewingDayIndex = (DateTime.now().weekday - 1).clamp(0, 6);
              }),
            ),
            SelectablePill(
              label: '下週',
              selected: weekIso == nextMonIso,
              onTap: () => setState(() => _viewingWeekStartIso = nextMonIso),
            ),
            SelectablePill(
              label: '下下週',
              selected: weekIso == next2MonIso,
              onTap: () => setState(() => _viewingWeekStartIso = next2MonIso),
            ),
          ],
        );

        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: (!isDesktop && _subTabIndex == 1)
              ? FloatingActionButton.extended(
                  onPressed: () => _openAreaEditor(context, state, null),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('新增區域'),
                )
              : null,
          body: Column(
            children: [
              Container(
                width: double.infinity,
                color: Colors.white,
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 20 : 14,
                  10,
                  isDesktop ? 20 : 14,
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Row 1: Sub-tabs (left) + Week controls or Add Area button (right)
                    Wrap(
                      alignment: isDesktop
                          ? WrapAlignment.spaceBetween
                          : WrapAlignment.start,
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        subTabGroup,
                        if (_subTabIndex == 0)
                          weekGroup
                        else
                          FilledButton.icon(
                            onPressed: () =>
                                _openAreaEditor(context, state, null),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(
                              Icons.add_location_alt_outlined,
                              size: 16,
                            ),
                            label: const Text('新增區域路段'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Row 2: Search + Context Actions / Filters
                    Wrap(
                      alignment: isDesktop
                          ? WrapAlignment.spaceBetween
                          : WrapAlignment.start,
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              width: isDesktop ? 260 : double.infinity,
                              child: TextField(
                                decoration: InputDecoration(
                                  hintText: _subTabIndex == 0
                                      ? '搜尋開單員姓名、工號或區域...'
                                      : '搜尋路段編號、名稱或五大區...',
                                  prefixIcon: const Icon(Icons.search, size: 18),
                                ),
                                onChanged: (v) => setState(() => _search = v),
                              ),
                            ),
                            if (_subTabIndex == 0) ...[
                              FilledButton.tonalIcon(
                                onPressed: () {
                                  state.copyRosterFromPreviousWeek(weekIso);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '已從上一週複製整週 7 天排班至 ${WeekDateUtils.formatWeekRange(weekIso)}',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.content_copy, size: 16),
                                label: const Text('從上一週複製整週'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  final srcDay =
                                      isDesktop ? 0 : _viewingDayIndex;
                                  state.copyRosterDayToAllForWeek(
                                    weekIso,
                                    srcDay,
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '已將${MockDataSeed.weekdayLabels[srcDay]}排班複製到該週全部 7 天',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.copy_all, size: 17),
                                label: Text(
                                  isDesktop
                                      ? '將週一複製到全週'
                                      : '將${MockDataSeed.weekdayLabels[_viewingDayIndex]}複製到全週',
                                ),
                              ),
                            ] else ...[
                              SelectablePill(
                                label: '全部 (${state.areas.length})',
                                selected: _catalogFilter == 'all',
                                onTap: () =>
                                    setState(() => _catalogFilter = 'all'),
                              ),
                              for (final d in districts)
                                SelectablePill(
                                  label: d,
                                  selected: _catalogFilter == d,
                                  onTap: () =>
                                      setState(() => _catalogFilter = d),
                                ),
                              SelectablePill(
                                label:
                                    '近距 ≤${state.ruleConfig.restrictedLowBatteryMaxDistanceKm.toStringAsFixed(1)}km',
                                selected: _catalogFilter == 'near',
                                onTap: () =>
                                    setState(() => _catalogFilter = 'near'),
                              ),
                              SelectablePill(
                                label: '中距',
                                selected: _catalogFilter == 'mid',
                                onTap: () =>
                                    setState(() => _catalogFilter = 'mid'),
                              ),
                              SelectablePill(
                                label: '遠距 >6km',
                                selected: _catalogFilter == 'far',
                                onTap: () =>
                                    setState(() => _catalogFilter = 'far'),
                              ),
                            ],
                          ],
                        ),
                        if (isDesktop && _subTabIndex == 0)
                          Text(
                            '點擊任一格開啟方塊選區牆（含今日空區篩選與休假切換）',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                    if (!isDesktop && _subTabIndex == 0) ...[
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var day = 0;
                                day < MockDataSeed.weekdayLabels.length;
                                day++) ...[
                              SelectablePill(
                                label:
                                    '${MockDataSeed.weekdayLabels[day]} ${WeekDateUtils.shortMonthDay(WeekDateUtils.dateForWeekDay(weekIso, day))} (${state.scheduledCountForWeekDay(weekIso, day)})',
                                selected: _viewingDayIndex == day,
                                onTap: () =>
                                    setState(() => _viewingDayIndex = day),
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _subTabIndex == 0
                    ? (!hasWeekData
                        ? _buildEmptyWeekPrompt(context, state, weekIso)
                        : (isDesktop
                            ? _buildDesktopWeeklyMatrix(context, state, weekIso)
                            : _buildMobileWeeklyRosterList(
                                context,
                                state,
                                weekIso,
                              )))
                    : _buildAreaCatalogWall(
                        context,
                        state,
                        availableWidth: width,
                        isDesktop: isDesktop,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmptyWeekPrompt(
    BuildContext context,
    AppState state,
    String weekIso,
  ) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.event_note_outlined,
              size: 44,
              color: Color(0xFF1A56DB),
            ),
            const SizedBox(height: 10),
            Text(
              '${WeekDateUtils.formatWeekRange(weekIso)} 尚未建立排班',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '您可以直接從上一週複製整週 7 天排班作為底稿，再針對輪休與換線人員微調，完全不會影響目前本週的配車作業。',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.grey.shade600,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                state.copyRosterFromPreviousWeek(weekIso);
              },
              icon: const Icon(Icons.content_copy),
              label: const Text('從上一週複製整週排班'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopWeeklyMatrix(
    BuildContext context,
    AppState state,
    String weekIso,
  ) {
    final q = _search.trim().toLowerCase();
    final officers = state.officers.where((o) {
      if (q.isEmpty) return true;
      if (o.name.toLowerCase().contains(q) ||
          o.employeeNo.toLowerCase().contains(q)) {
        return true;
      }
      for (var d = 0; d < 7; d++) {
        final area =
            state.areaById(state.rosterAreaIdForWeek(weekIso, d, o.id));
        if (area != null && area.matchesQuery(q)) {
          return true;
        }
      }
      return false;
    }).toList();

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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 170,
                    child: Text('開單員 / 個人係數', style: _rosterThStyle),
                  ),
                  for (var d = 0; d < 7; d++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '${MockDataSeed.weekdayLabels[d]} ${WeekDateUtils.shortMonthDay(WeekDateUtils.dateForWeekDay(weekIso, d))} (${state.scheduledCountForWeekDay(weekIso, d)})',
                          style: d == 6
                              ? _rosterThStyle.copyWith(
                                  color: const Color(0xFFB91C1C),
                                )
                              : _rosterThStyle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: officers.length,
                separatorBuilder: (_, _) =>
                    Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final officer = officers[index];
                  return Container(
                    color:
                        index.isEven ? Colors.white : const Color(0xFFFAFCFF),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 170,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${officer.name} (${officer.employeeNo})',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: officer.isActive
                                      ? const Color(0xFF0F172A)
                                      : Colors.grey.shade400,
                                  decoration: officer.isActive
                                      ? null
                                      : TextDecoration.lineThrough,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                !officer.isActive
                                    ? '已停用（離職／長假）'
                                    : officer.usesOwnScooter
                                        ? '自備車 · ${officer.mileageFactor.toStringAsFixed(2)}x'
                                        : '${officer.habitLabel} ${officer.mileageFactor.toStringAsFixed(2)}x',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: !officer.isActive
                                      ? const Color(0xFFDC2626)
                                      : officer.usesOwnScooter
                                          ? const Color(0xFF0F766E)
                                          : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (var d = 0; d < 7; d++)
                          Expanded(
                            child: _buildMatrixCell(
                              context,
                              state,
                              weekIso,
                              officer,
                              d,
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

  Widget _buildMatrixCell(
    BuildContext context,
    AppState state,
    String weekIso,
    Officer officer,
    int dayIndex,
  ) {
    final areaId = state.rosterAreaIdForWeek(weekIso, dayIndex, officer.id);
    final area = state.areaById(areaId);
    final restrictedMax = state.ruleConfig.restrictedLowBatteryMaxDistanceKm;

    final Color tintColor;
    if (area == null) {
      tintColor = Colors.grey.shade100;
    } else if (area.distanceFromCompanyKm <= restrictedMax) {
      tintColor = const Color(0xFFF0FDF4);
    } else if (area.distanceFromCompanyKm <= 6.0) {
      tintColor = const Color(0xFFFFFBEB);
    } else {
      tintColor = const Color(0xFFFEF2F2);
    }

    final cellBox = Material(
      color: tintColor,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: () => _pickAreaForOfficer(
          context,
          state,
          weekIso,
          officer,
          dayIndex,
          areaId,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: area == null
              ? Text(
                  '休假',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${area.code} ${area.name}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1E293B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${area.distanceFromCompanyKm.toStringAsFixed(1)}km${area.routeCount > 0 ? ' · ${area.routeCount}條路' : ''} · ${officer.estimateDailyKm(area).toStringAsFixed(0)}km',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: area != null && area.routes.isNotEmpty
          ? Tooltip(
              message:
                  '[${area.code}] ${area.name}（${area.district} · 共 ${area.routeCount} 條路）\n${area.routesSummary}',
              child: cellBox,
            )
          : cellBox,
    );
  }

  Widget _buildAreaCatalogWall(
    BuildContext context,
    AppState state, {
    required double availableWidth,
    required bool isDesktop,
  }) {
    final q = _search.trim().toLowerCase();
    final nearMax = state.ruleConfig.restrictedLowBatteryMaxDistanceKm;
    final areas = state.areas.where((a) {
      if (q.isNotEmpty && !a.matchesQuery(q)) return false;
      if (_catalogFilter == 'near') return a.distanceFromCompanyKm <= nearMax;
      if (_catalogFilter == 'mid') {
        return a.distanceFromCompanyKm > nearMax &&
            a.distanceFromCompanyKm <= 6.0;
      }
      if (_catalogFilter == 'far') return a.distanceFromCompanyKm > 6.0;
      if (_catalogFilter != 'all') return a.district == _catalogFilter;
      return true;
    }).toList();

    if (areas.isEmpty) {
      return const Center(child: Text('目前篩選條件下尚無區域路段'));
    }

    final pad = isDesktop ? 20.0 : 12.0;
    final innerWidth = (availableWidth - pad * 2).clamp(260.0, 2400.0);
    const spacing = 10.0;
    final int cols;
    if (innerWidth >= 1180) {
      cols = 4;
    } else if (innerWidth >= 860) {
      cols = 3;
    } else if (innerWidth >= 540) {
      cols = 2;
    } else {
      cols = 1;
    }
    final tileWidth =
        ((innerWidth - spacing * (cols - 1)) / cols).clamp(220.0, 720.0);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 14, pad, isDesktop ? 24 : 84),
      child: Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final area in areas)
            SizedBox(
              width: cols == 1 ? innerWidth : tileWidth,
              child: _buildAreaCatalogTile(context, state, area, nearMax, q),
            ),
        ],
      ),
    );
  }

  Widget _buildAreaCatalogTile(
    BuildContext context,
    AppState state,
    PatrolArea area,
    double nearMax,
    String searchLower,
  ) {
    final accent = _distanceAccent(area.distanceFromCompanyKm, nearMax);
    final routeMatch = searchLower.isNotEmpty &&
        area.routes.any((r) => r.toLowerCase().contains(searchLower));
    final isExpanded = _expandedAreaIds.contains(area.id) || routeMatch;
    final shownRoutes =
        isExpanded ? area.routes : area.routes.take(3).toList();
    final hiddenCount = area.routes.length - shownRoutes.length;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: routeMatch ? const Color(0xFFEAB308) : Colors.grey.shade200,
          width: routeMatch ? 1.4 : 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: accent, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(10, 9, 9, 9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F1FD),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      area.code,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1A56DB),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      area.district,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                  if (area.routeCount > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${area.routeCount} 條路',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _openAreaEditor(context, state, area),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: const Text(
                        '編輯路線',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      area.name,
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
                    restrictedMaxKm: nearMax,
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '距${state.ruleConfig.companyAddress} ${area.distanceFromCompanyKm.toStringAsFixed(1)}km · 巡查 ${area.basePatrolKm.toStringAsFixed(0)}km · 日約 ${area.baseTotalDayKm.toStringAsFixed(0)}km',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
              if (area.routes.isNotEmpty) ...[
                const SizedBox(height: 7),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final r in shownRoutes)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: (searchLower.isNotEmpty &&
                                        r.toLowerCase().contains(searchLower))
                                    ? const Color(0xFFFEF08A)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: (searchLower.isNotEmpty &&
                                          r.toLowerCase().contains(searchLower))
                                      ? const Color(0xFFEAB308)
                                      : Colors.grey.shade300,
                                ),
                              ),
                              child: Text(
                                r,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: (searchLower.isNotEmpty &&
                                          r.toLowerCase().contains(searchLower))
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: (searchLower.isNotEmpty &&
                                          r.toLowerCase().contains(searchLower))
                                      ? const Color(0xFF854D0E)
                                      : const Color(0xFF334155),
                                ),
                              ),
                            ),
                          if (hiddenCount > 0)
                            InkWell(
                              borderRadius: BorderRadius.circular(5),
                              onTap: () => setState(
                                () => _expandedAreaIds.add(area.id),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8F1FD),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  '+ 展開其餘 $hiddenCount 條',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1E40AF),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (isExpanded && area.routes.length > 3 && !routeMatch)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: InkWell(
                            onTap: () => setState(
                              () => _expandedAreaIds.remove(area.id),
                            ),
                            child: Text(
                              '▲ 收合道路明細',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileWeeklyRosterList(
    BuildContext context,
    AppState state,
    String weekIso,
  ) {
    final q = _search.trim().toLowerCase();
    final officers = state.officers.where((o) {
      if (q.isEmpty) return true;
      final area = state.areaById(
        state.rosterAreaIdForWeek(weekIso, _viewingDayIndex, o.id),
      );
      return o.name.toLowerCase().contains(q) ||
          o.employeeNo.toLowerCase().contains(q) ||
          (area?.name.toLowerCase().contains(q) ?? false) ||
          (area?.code.toLowerCase().contains(q) ?? false);
    }).toList();

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: officers.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final officer = officers[index];
        final areaId =
            state.rosterAreaIdForWeek(weekIso, _viewingDayIndex, officer.id);
        final area = state.areaById(areaId);
        final estKm = area == null ? null : officer.estimateDailyKm(area);

        return Card(
          child: ListTile(
            title: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${officer.name} (${officer.employeeNo})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                if (!officer.isActive)
                  const Text(
                    '已停用',
                    style: TextStyle(fontSize: 11.5, color: Color(0xFFDC2626)),
                  ),
                if (area != null)
                  DistanceBadge(
                    area: area,
                    restrictedMaxKm:
                        state.ruleConfig.restrictedLowBatteryMaxDistanceKm,
                  ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                area == null
                    ? '當日休假 ／ 未安排區域'
                    : '[${area.code}] ${area.name}（${area.district}）· 預計騎行 ${estKm!.toStringAsFixed(1)} km（個人係數 ${officer.mileageFactor.toStringAsFixed(2)}x）',
                style: TextStyle(
                  fontSize: 12.5,
                  color: area == null
                      ? Colors.grey.shade500
                      : Colors.grey.shade800,
                ),
              ),
            ),
            trailing: OutlinedButton(
              onPressed: () => _pickAreaForOfficer(
                context,
                state,
                weekIso,
                officer,
                _viewingDayIndex,
                areaId,
              ),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text('選區'),
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickAreaForOfficer(
    BuildContext context,
    AppState state,
    String weekIso,
    Officer officer,
    int dayIndex,
    String? currentAreaId,
  ) async {
    final selected = await showDialog<String?>(
      context: context,
      builder: (_) => _AreaTilePickerDialog(
        weekIso: weekIso,
        officer: officer,
        dayIndex: dayIndex,
        currentAreaId: currentAreaId,
      ),
    );

    if (selected == null) return;
    if (selected == '__OFF__') {
      state.setRosterAreaForWeek(weekIso, dayIndex, officer.id, null);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '已將 ${officer.name}（${MockDataSeed.weekdayLabels[dayIndex]}）設為當日休假',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
      }
      return;
    }

    // Check if another active officer already has this area on the same day
    final otherNames = <String>[];
    for (final other in state.officers) {
      if (other.id == officer.id || !other.isActive) continue;
      if (state.rosterAreaIdForWeek(weekIso, dayIndex, other.id) == selected) {
        otherNames.add(other.name);
      }
    }

    state.setRosterAreaForWeek(weekIso, dayIndex, officer.id, selected);
    if (context.mounted) {
      final area = state.areaById(selected);
      final msg = area == null
          ? '已更新區域'
          : otherNames.isNotEmpty
              ? '已設定 ${officer.name} → [${area.code}] ${area.name}（提醒：當日 ${otherNames.join('、')} 也排在此區）'
              : '已設定 ${officer.name} → [${area.code}] ${area.name}';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(msg),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  Future<void> _openAreaEditor(
    BuildContext context,
    AppState state,
    PatrolArea? existing,
  ) async {
    final nextCode = 'A${(state.areas.length + 1).toString().padLeft(2, '0')}';
    final codeCtrl = TextEditingController(text: existing?.code ?? nextCode);
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final newRoadCtrl = TextEditingController();
    final routes = List<String>.from(existing?.routes ?? const <String>[]);
    final zoneOptions = <String>[
      ...PatrolArea.nanxiZones,
      if (existing != null &&
          existing.district.trim().isNotEmpty &&
          !PatrolArea.nanxiZones.contains(existing.district))
        existing.district,
    ];
    var selectedZone =
        existing != null && zoneOptions.contains(existing.district)
            ? existing.district
            : PatrolArea.nanxiZones.first;
    var distKm = existing?.distanceFromCompanyKm ?? 2.0;
    var patrolKm = existing?.basePatrolKm ?? 28.0;

    final result = await showDialog<PatrolArea>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            void addRoadsFromInput() {
              final parsed = PatrolArea.parseRoutes(newRoadCtrl.text);
              if (parsed.isEmpty) return;
              setModalState(() {
                for (final r in parsed) {
                  if (!routes.contains(r)) routes.add(r);
                }
                newRoadCtrl.clear();
              });
            }

            return AlertDialog(
              title: Text(
                existing == null
                    ? '新增區域路段包'
                    : '編輯路段包 [${existing.code}] ${existing.name}',
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: codeCtrl,
                              decoration:
                                  const InputDecoration(labelText: '區域編號'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: selectedZone,
                              decoration: const InputDecoration(
                                labelText: '南西場五大區',
                              ),
                              items: zoneOptions
                                  .map(
                                    (z) => DropdownMenuItem(
                                      value: z,
                                      child: Text(z),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedZone = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: nameCtrl,
                        decoration:
                            const InputDecoration(labelText: '線路簡稱 ／ 區域名稱'),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '距${state.ruleConfig.companyAddress}：${distKm.toStringAsFixed(1)} km（最遠 8.5 km）',
                      ),
                      Slider(
                        value: distKm,
                        min: 0.2,
                        max: 8.5,
                        divisions: 83,
                        onChanged: (v) => setModalState(
                          () => distKm = double.parse(v.toStringAsFixed(1)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('整組繞行基準里程：${patrolKm.toStringAsFixed(0)} km'),
                      Slider(
                        value: patrolKm,
                        min: 10,
                        max: 70,
                        divisions: 60,
                        onChanged: (v) =>
                            setModalState(() => patrolKm = v.roundToDouble()),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            '包含路線清單（共 ${routes.length} 條路）',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '可用頓號一次貼多條',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(minHeight: 68),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: routes.isEmpty
                            ? Text(
                                '尚未加入道路，請於下方輸入路名加入（如：漢中街、成都路、峨眉街）',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.grey.shade500,
                                ),
                              )
                            : Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (var i = 0; i < routes.length; i++)
                                    InputChip(
                                      label: Text(
                                        '${i + 1}. ${routes[i]}',
                                        style: const TextStyle(fontSize: 11.5),
                                      ),
                                      visualDensity: VisualDensity.compact,
                                      onDeleted: () => setModalState(
                                        () => routes.removeAt(i),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: newRoadCtrl,
                              decoration: const InputDecoration(
                                hintText: '輸入路名（如：峨眉街、昆明街）按 Enter 加入...',
                              ),
                              onSubmitted: (_) => addRoadsFromInput(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.tonal(
                            onPressed: addRoadsFromInput,
                            child: const Text('＋ 加入'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    final pending = PatrolArea.parseRoutes(newRoadCtrl.text);
                    for (final r in pending) {
                      if (!routes.contains(r)) routes.add(r);
                    }
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final code = codeCtrl.text.trim().isEmpty
                        ? nextCode
                        : codeCtrl.text.trim().toUpperCase();
                    Navigator.of(context).pop(
                      existing == null
                          ? PatrolArea(
                              id: 'area_${DateTime.now().millisecondsSinceEpoch}',
                              code: code,
                              name: name,
                              district: selectedZone,
                              distanceFromCompanyKm: distKm,
                              basePatrolKm: patrolKm,
                              routes: routes,
                            )
                          : existing.copyWith(
                              code: code,
                              name: name,
                              district: selectedZone,
                              distanceFromCompanyKm: distKm,
                              basePatrolKm: patrolKm,
                              routes: routes,
                            ),
                    );
                  },
                  child: const Text('儲存'),
                ),
              ],
            );
          },
        );
      },
    );

    codeCtrl.dispose();
    nameCtrl.dispose();
    newRoadCtrl.dispose();

    if (result != null) {
      if (existing == null) {
        state.addArea(result);
      } else {
        state.updateArea(result);
      }
    }
  }
}

class _AreaTilePickerDialog extends StatefulWidget {
  const _AreaTilePickerDialog({
    required this.weekIso,
    required this.officer,
    required this.dayIndex,
    required this.currentAreaId,
  });

  final String weekIso;
  final Officer officer;
  final int dayIndex;
  final String? currentAreaId;

  @override
  State<_AreaTilePickerDialog> createState() => _AreaTilePickerDialogState();
}

class _AreaTilePickerDialogState extends State<_AreaTilePickerDialog> {
  String _search = '';
  String _filter = 'all'; // 'all' | 'empty' | 'near' | 'mid' | 'far' | district

  Color _tierColor(double dist, double nearMax) {
    if (dist <= nearMax) return const Color(0xFF16A34A);
    if (dist <= 6.0) return const Color(0xFFD97706);
    return const Color(0xFFDC2626);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final nearMax = state.ruleConfig.restrictedLowBatteryMaxDistanceKm;
    final dateStr =
        WeekDateUtils.isoDateForWeekDay(widget.weekIso, widget.dayIndex);
    final dayLabel = MockDataSeed.weekdayLabels[widget.dayIndex];
    final currentArea = state.areaById(widget.currentAreaId);
    final defaultArea = state.areaById(widget.officer.defaultAreaId);

    // Map each areaId -> list of active officers assigned on this day
    final assignedByArea = <String, List<Officer>>{};
    for (final o in state.officers) {
      if (!o.isActive) continue;
      final aid = state.rosterAreaIdForWeek(widget.weekIso, widget.dayIndex, o.id);
      if (aid != null) {
        assignedByArea.putIfAbsent(aid, () => []).add(o);
      }
    }

    final emptyCount =
        state.areas.where((a) => !assignedByArea.containsKey(a.id)).length;
    final districts = <String>{
      ...PatrolArea.nanxiZones,
      for (final a in state.areas)
        if (!PatrolArea.nanxiZones.contains(a.district) &&
            a.district.trim().isNotEmpty)
          a.district,
    }.toList();

    final q = _search.trim().toLowerCase();
    final filteredAreas = state.areas.where((a) {
      if (q.isNotEmpty && !a.matchesQuery(q)) return false;
      if (_filter == 'empty') return !assignedByArea.containsKey(a.id);
      if (_filter == 'near') return a.distanceFromCompanyKm <= nearMax;
      if (_filter == 'mid') {
        return a.distanceFromCompanyKm > nearMax &&
            a.distanceFromCompanyKm <= 6.0;
      }
      if (_filter == 'far') return a.distanceFromCompanyKm > 6.0;
      if (_filter != 'all') return a.district == _filter;
      return true;
    }).toList();

    final size = MediaQuery.sizeOf(context);
    final dialogWidth = math.min(size.width - 32, 980.0);
    final dialogHeight = math.min(size.height - 64, 660.0);

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: dialogWidth,
        height: dialogHeight,
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '設定 ${widget.officer.name} 的 $dateStr（$dayLabel）區域',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE8F1FD),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            currentArea == null
                                ? '目前：當日休假'
                                : '目前：[${currentArea.code}] ${currentArea.name}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E40AF),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: '關閉',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Search + Quick Actions + Filter Pills
            Container(
              width: double.infinity,
              color: const Color(0xFFF8FAFC),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: dialogWidth >= 680 ? 250 : double.infinity,
                        child: TextField(
                          decoration: const InputDecoration(
                            hintText: '搜尋編號 (A01~A50)、路名或五大區...',
                            prefixIcon: Icon(Icons.search, size: 18),
                          ),
                          onChanged: (v) => setState(() => _search = v),
                        ),
                      ),
                      if (defaultArea != null)
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              Navigator.of(context).pop(defaultArea.id),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.star_outline, size: 16),
                          label: Text(
                            '套用常駐區：[${defaultArea.code}] ${defaultArea.name}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            Navigator.of(context).pop('__OFF__'),
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: const Color(0xFFB91C1C),
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          backgroundColor: const Color(0xFFFEF2F2),
                        ),
                        icon: const Icon(Icons.event_busy_outlined, size: 16),
                        label: const Text(
                          '設為當日休假 / 不出勤',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        SelectablePill(
                          label: '全部 (${state.areas.length})',
                          selected: _filter == 'all',
                          onTap: () => setState(() => _filter = 'all'),
                        ),
                        const SizedBox(width: 6),
                        SelectablePill(
                          label: '只看今日空區 ($emptyCount)',
                          icon: Icons.check_circle_outline,
                          selected: _filter == 'empty',
                          onTap: () => setState(() => _filter = 'empty'),
                        ),
                        for (final d in districts) ...[
                          const SizedBox(width: 6),
                          SelectablePill(
                            label: d,
                            selected: _filter == d,
                            onTap: () => setState(() => _filter = d),
                          ),
                        ],
                        const SizedBox(width: 6),
                        SelectablePill(
                          label: '近距 ≤${nearMax.toStringAsFixed(1)}km',
                          selected: _filter == 'near',
                          onTap: () => setState(() => _filter = 'near'),
                        ),
                        const SizedBox(width: 6),
                        SelectablePill(
                          label: '中距',
                          selected: _filter == 'mid',
                          onTap: () => setState(() => _filter = 'mid'),
                        ),
                        const SizedBox(width: 6),
                        SelectablePill(
                          label: '遠距 >6km',
                          selected: _filter == 'far',
                          onTap: () => setState(() => _filter = 'far'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // 50-Area Tile Grid
            Expanded(
              child: Container(
                color: const Color(0xFFF5F7FB),
                child: filteredAreas.isEmpty
                    ? const Center(child: Text('無符合篩選條件的區域'))
                    : LayoutBuilder(
                        builder: (context, gridConstraints) {
                          final innerW =
                              (gridConstraints.maxWidth - 28).clamp(220.0, 2000.0);
                          const spacing = 8.0;
                          final int cols;
                          if (innerW >= 840) {
                            cols = 5;
                          } else if (innerW >= 640) {
                            cols = 4;
                          } else if (innerW >= 460) {
                            cols = 3;
                          } else {
                            cols = 2;
                          }
                          final tileW = ((innerW - spacing * (cols - 1)) / cols)
                              .clamp(130.0, 420.0);

                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(14),
                            child: Wrap(
                              spacing: spacing,
                              runSpacing: spacing,
                              children: [
                                for (final a in filteredAreas)
                                  SizedBox(
                                    width: tileW,
                                    child: _buildPickerTile(
                                      area: a,
                                      nearMax: nearMax,
                                      isCurrent: a.id == widget.currentAreaId,
                                      others: (assignedByArea[a.id] ?? const [])
                                          .where(
                                            (o) => o.id != widget.officer.id,
                                          )
                                          .toList(),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
            const Divider(height: 1),
            // Footer
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '顯示 ${filteredAreas.length} / ${state.areas.length} 個區域 · 左色條：綠近距／橘中距／紅遠距',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('取消'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPickerTile({
    required PatrolArea area,
    required double nearMax,
    required bool isCurrent,
    required List<Officer> others,
  }) {
    final accent = _tierColor(area.distanceFromCompanyKm, nearMax);
    final isTaken = others.isNotEmpty;
    final estKm = widget.officer.estimateDailyKm(area);

    final Widget statusBadge;
    if (isCurrent) {
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: const Color(0xFF1A56DB),
          borderRadius: BorderRadius.circular(5),
        ),
        child: const Text(
          '✓ 目前',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      );
    } else if (isTaken) {
      statusBadge = Flexible(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            '已排：${others.first.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB45309),
            ),
          ),
        ),
      );
    } else {
      statusBadge = Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: const Color(0xFFDCFCE7),
          borderRadius: BorderRadius.circular(5),
        ),
        child: const Text(
          '空區',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Color(0xFF15803D),
          ),
        ),
      );
    }

    final q = _search.trim().toLowerCase();
    final matchedRoad = q.isEmpty
        ? null
        : area.routes.where((r) => r.toLowerCase().contains(q)).firstOrNull;

    final tileWidget = Container(
      decoration: BoxDecoration(
        color: isCurrent
            ? const Color(0xFFEFF6FF)
            : isTaken
                ? Colors.white.withValues(alpha: 0.82)
                : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCurrent
              ? const Color(0xFF1A56DB)
              : matchedRoad != null
                  ? const Color(0xFFEAB308)
                  : Colors.grey.shade200,
          width: isCurrent || matchedRoad != null ? 1.5 : 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(area.id),
            child: Container(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: accent, width: 4)),
              ),
              padding: const EdgeInsets.fromLTRB(8, 7, 7, 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        area.code,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 4),
                      statusBadge,
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    area.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  if (matchedRoad != null) ...[
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF08A),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '含：$matchedRoad',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF854D0E),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${area.district}${area.routeCount > 0 ? '·${area.routeCount}條路' : ''}·${area.distanceFromCompanyKm.toStringAsFixed(1)}km',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '估${estKm.toStringAsFixed(0)}km',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (area.routes.isEmpty) return tileWidget;
    return Tooltip(
      message: '[${area.code}] 包含 ${area.routeCount} 條路：\n${area.routesSummary}',
      child: tileWidget,
    );
  }
}

const TextStyle _rosterThStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: Color(0xFF475569),
);
