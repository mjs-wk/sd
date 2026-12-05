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
  int _subTabIndex = 0; // 0 = 週六天排班, 1 = 區域路段庫
  String? _viewingWeekStartIso;
  int _viewingDayIndex = 0;
  String _search = '';

  String _activeWeekIso(AppState state) {
    _viewingWeekStartIso ??= state.selectedWeekStartIso;
    return _viewingWeekStartIso!;
  }

  Future<void> _pickWeekFromCalendar(BuildContext context, String currentWeekIso) async {
    final initial = WeekDateUtils.dateForWeekDay(currentWeekIso, _viewingDayIndex);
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
    final baseMonIso = WeekDateUtils.toIsoDate(WeekDateUtils.activeWorkWeekMonday(now));
    final prevMonIso = WeekDateUtils.shiftWeek(baseMonIso, -1);
    final nextMonIso = WeekDateUtils.shiftWeek(baseMonIso, 1);
    final next2MonIso = WeekDateUtils.shiftWeek(baseMonIso, 2);
    final weekBadge = WeekDateUtils.relativeWeekBadge(weekIso, now);
    final hasWeekData = state.hasRosterForWeek(weekIso);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        return Column(
          children: [
            Container(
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
                  // Sub-tab + Week Switcher bar
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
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
                      if (_subTabIndex == 0) ...[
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
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Search + Week Copy Actions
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
                                : '搜尋路段名稱、編號或行政區...',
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
                            final srcDay = isDesktop ? 0 : _viewingDayIndex;
                            state.copyRosterDayToAllForWeek(weekIso, srcDay);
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
                        if (isDesktop)
                          Text(
                            '點擊任一格即可調班或設休假；本週與下週獨立儲存',
                            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                          ),
                      ],
                    ],
                  ),
                  if (!isDesktop && _subTabIndex == 0) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (var day = 0; day < MockDataSeed.weekdayLabels.length; day++) ...[
                            SelectablePill(
                              label:
                                  '${MockDataSeed.weekdayLabels[day]} ${WeekDateUtils.shortMonthDay(WeekDateUtils.dateForWeekDay(weekIso, day))} (${state.scheduledCountForWeekDay(weekIso, day)})',
                              selected: _viewingDayIndex == day,
                              onTap: () => setState(() => _viewingDayIndex = day),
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
                          : _buildMobileWeeklyRosterList(context, state, weekIso)))
                  : (isDesktop
                      ? _buildDesktopAreaTable(context, state)
                      : _buildMobileAreaCatalogList(context, state)),
            ),
          ],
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
            const Icon(Icons.event_note_outlined, size: 44, color: Color(0xFF1A56DB)),
            const SizedBox(height: 10),
            Text(
              '${WeekDateUtils.formatWeekRange(weekIso)} 尚未建立排班',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '您可以直接從上一週複製整週 7 天排班作為底稿，再針對輪休與換線人員微調，完全不會影響目前本週的配車作業。',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600, height: 1.5),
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
      if (o.name.toLowerCase().contains(q) || o.employeeNo.toLowerCase().contains(q)) {
        return true;
      }
      for (var d = 0; d < 7; d++) {
        final area = state.areaById(state.rosterAreaIdForWeek(weekIso, d, o.id));
        if (area != null &&
            (area.name.toLowerCase().contains(q) || area.code.toLowerCase().contains(q))) {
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
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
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
                              ? _rosterThStyle.copyWith(color: const Color(0xFFB91C1C))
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
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final officer = officers[index];
                  return Container(
                    color: index.isEven ? Colors.white : const Color(0xFFFAFCFF),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
                                  decoration:
                                      officer.isActive ? null : TextDecoration.lineThrough,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                !officer.isActive
                                    ? '暫停出勤'
                                    : officer.usesOwnScooter
                                        ? '自備車 · ${officer.mileageFactor.toStringAsFixed(2)}x'
                                        : '${officer.habitLabel} ${officer.mileageFactor.toStringAsFixed(2)}x',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: !officer.isActive
                                      ? const Color(0xFFDC2626)
                                      : officer.usesOwnScooter
                                          ? const Color(0xFFB45309)
                                          : Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (var d = 0; d < 7; d++)
                          Expanded(
                            child: _buildMatrixCell(context, state, weekIso, officer, d),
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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: tintColor,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: () =>
              _pickAreaForOfficer(context, state, weekIso, officer, dayIndex, areaId),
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
                        '${area.distanceFromCompanyKm.toStringAsFixed(1)}km · ${officer.estimateDailyKm(area).toStringAsFixed(0)}km/日',
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopAreaTable(BuildContext context, AppState state) {
    final q = _search.trim().toLowerCase();
    final areas = state.areas.where((a) {
      if (q.isEmpty) return true;
      return a.name.toLowerCase().contains(q) ||
          a.code.toLowerCase().contains(q) ||
          a.district.toLowerCase().contains(q);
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 72, child: Text('編號', style: _rosterThStyle)),
                  Expanded(flex: 24, child: Text('路段 / 區域名稱', style: _rosterThStyle)),
                  Expanded(flex: 10, child: Text('行政區', style: _rosterThStyle)),
                  Expanded(flex: 15, child: Text('距公司距離 / 分級', style: _rosterThStyle)),
                  Expanded(flex: 12, child: Text('基準巡查里程', style: _rosterThStyle)),
                  Expanded(flex: 14, child: Text('往返日預估（標準員）', style: _rosterThStyle)),
                  SizedBox(
                    width: 64,
                    child: Text('編輯', style: _rosterThStyle, textAlign: TextAlign.right),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: areas.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final area = areas[index];
                  return Container(
                    color: index.isEven ? Colors.white : const Color(0xFFFAFCFF),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 72,
                          child: Text(
                            area.code,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A56DB),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 24,
                          child: Text(
                            area.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 10,
                          child: Text(
                            area.district,
                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                          ),
                        ),
                        Expanded(
                          flex: 15,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: DistanceBadge(
                              area: area,
                              restrictedMaxKm:
                                  state.ruleConfig.restrictedLowBatteryMaxDistanceKm,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 12,
                          child: Text('${area.basePatrolKm.toStringAsFixed(0)} km'),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(
                            '${area.baseTotalDayKm.toStringAsFixed(1)} km',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              tooltip: '編輯區域參數',
                              onPressed: () => _editAreaDialog(context, state, area),
                            ),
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

  Widget _buildMobileWeeklyRosterList(
    BuildContext context,
    AppState state,
    String weekIso,
  ) {
    final q = _search.trim().toLowerCase();
    final officers = state.officers.where((o) {
      if (q.isEmpty) return true;
      final area =
          state.areaById(state.rosterAreaIdForWeek(weekIso, _viewingDayIndex, o.id));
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
        final areaId = state.rosterAreaIdForWeek(weekIso, _viewingDayIndex, officer.id);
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
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
                if (!officer.isActive)
                  const Text(
                    '暫停出勤',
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
                  color: area == null ? Colors.grey.shade500 : Colors.grey.shade800,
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
              child: const Text('調班'),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileAreaCatalogList(BuildContext context, AppState state) {
    final q = _search.trim().toLowerCase();
    final areas = state.areas.where((a) {
      if (q.isEmpty) return true;
      return a.name.toLowerCase().contains(q) ||
          a.code.toLowerCase().contains(q) ||
          a.district.toLowerCase().contains(q);
    }).toList();

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: areas.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final area = areas[index];
        return Card(
          child: ListTile(
            title: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '[${area.code}] ${area.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                ),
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
                '${area.district} · 距南西場 ${area.distanceFromCompanyKm.toStringAsFixed(1)} km · 基準巡查 ${area.basePatrolKm.toStringAsFixed(0)} km（往返合計約 ${area.baseTotalDayKm.toStringAsFixed(1)} km）',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: '編輯區域參數',
              onPressed: () => _editAreaDialog(context, state, area),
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
    var filterText = '';
    final dateStr = WeekDateUtils.isoDateForWeekDay(weekIso, dayIndex);
    final selected = await showDialog<String?>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filteredAreas = state.areas.where((a) {
              if (filterText.trim().isEmpty) return true;
              final q = filterText.trim().toLowerCase();
              return a.name.toLowerCase().contains(q) ||
                  a.code.toLowerCase().contains(q) ||
                  a.district.toLowerCase().contains(q);
            }).toList();

            return AlertDialog(
              title: Text(
                '設定 ${officer.name} 的 $dateStr（${MockDataSeed.weekdayLabels[dayIndex]}）區域',
              ),
              content: SizedBox(
                width: 440,
                height: 440,
                child: Column(
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: '搜尋路段名稱或編號...',
                        prefixIcon: Icon(Icons.search, size: 18),
                      ),
                      onChanged: (v) => setModalState(() => filterText = v),
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.event_busy_outlined, color: Colors.grey),
                      title: const Text('設為當日休假 ／ 不出勤'),
                      selected: currentAreaId == null,
                      onTap: () => Navigator.of(context).pop('__OFF__'),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filteredAreas.length,
                        itemBuilder: (context, idx) {
                          final a = filteredAreas[idx];
                          return ListTile(
                            dense: true,
                            selected: a.id == currentAreaId,
                            title: Text('[${a.code}] ${a.name}'),
                            subtitle: Text(
                              '${a.district} · 距公司 ${a.distanceFromCompanyKm.toStringAsFixed(1)}km · 預計 ${officer.estimateDailyKm(a).toStringAsFixed(1)}km',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onTap: () => Navigator.of(context).pop(a.id),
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
          },
        );
      },
    );

    if (selected == null) return;
    if (selected == '__OFF__') {
      state.setRosterAreaForWeek(weekIso, dayIndex, officer.id, null);
    } else {
      state.setRosterAreaForWeek(weekIso, dayIndex, officer.id, selected);
    }
  }

  Future<void> _editAreaDialog(
    BuildContext context,
    AppState state,
    PatrolArea area,
  ) async {
    final nameCtrl = TextEditingController(text: area.name);
    var distKm = area.distanceFromCompanyKm;
    var patrolKm = area.basePatrolKm;

    final updated = await showDialog<PatrolArea>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: Text('編輯路段 [${area.code}]'),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: '路段 ／ 區域名稱'),
                    ),
                    const SizedBox(height: 14),
                    Text('距南西場：${distKm.toStringAsFixed(1)} km（最遠 8.5 km）'),
                    Slider(
                      value: distKm,
                      min: 0.2,
                      max: 8.5,
                      divisions: 83,
                      onChanged: (v) => setModalState(
                        () => distKm = double.parse(v.toStringAsFixed(1)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text('基準巡查里程：${patrolKm.toStringAsFixed(0)} km'),
                    Slider(
                      value: patrolKm,
                      min: 10,
                      max: 70,
                      divisions: 60,
                      onChanged: (v) => setModalState(() => patrolKm = v.roundToDouble()),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    Navigator.of(context).pop(
                      area.copyWith(
                        name: nameCtrl.text.trim().isEmpty
                            ? area.name
                            : nameCtrl.text.trim(),
                        distanceFromCompanyKm: distKm,
                        basePatrolKm: patrolKm,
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

    nameCtrl.dispose();
    if (updated != null) {
      state.updateArea(updated);
    }
  }
}

const TextStyle _rosterThStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: Color(0xFF475569),
);
