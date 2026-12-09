import 'package:flutter/material.dart';

import '../../../core/models/officer.dart';
import '../../../core/services/app_state.dart';
import '../../../core/widgets/status_widgets.dart';

enum _OfficerViewMode { wall, zones }

enum _OfficerZoneGroup { status, habit }

enum _OfficerFilter { all, active, inactive, company, own, low, high }

enum _OfficerSort { empNo, factorDesc, estKmDesc }

class OfficersPage extends StatefulWidget {
  const OfficersPage({super.key});

  @override
  State<OfficersPage> createState() => _OfficersPageState();
}

class _OfficersPageState extends State<OfficersPage> {
  _OfficerViewMode _viewMode = _OfficerViewMode.wall;
  _OfficerZoneGroup _zoneGroup = _OfficerZoneGroup.status;
  _OfficerFilter _filter = _OfficerFilter.all;
  _OfficerSort _sort = _OfficerSort.empNo;
  String _search = '';

  (Color bg, Color fg, Color accent) _habitPalette(Officer o) {
    if (o.mileageFactor <= 0.92) {
      return (
        const Color(0xFFDCFCE7),
        const Color(0xFF15803D),
        const Color(0xFF16A34A),
      );
    }
    if (o.mileageFactor >= 1.10) {
      return (
        const Color(0xFFFFF3E0),
        const Color(0xFFC2410C),
        const Color(0xFFD97706),
      );
    }
    return (
      const Color(0xFFE8F1FD),
      const Color(0xFF1D4ED8),
      const Color(0xFF1A56DB),
    );
  }

  Color _tileAccent(Officer o) {
    if (!o.isActive) return const Color(0xFF94A3B8);
    if (o.usesOwnScooter) return const Color(0xFF0F766E);
    return _habitPalette(o).$3;
  }

  double _estDailyKm(AppState state, Officer o) {
    final area = state.areaById(o.defaultAreaId);
    return area == null ? 0.0 : o.estimateDailyKm(area);
  }

  List<Officer> _filteredOfficers(AppState state) {
    final q = _search.trim().toLowerCase();
    final list = state.officers.where((o) {
      if (q.isNotEmpty) {
        final area = state.areaById(o.defaultAreaId);
        final match = o.name.toLowerCase().contains(q) ||
            o.employeeNo.toLowerCase().contains(q) ||
            (area?.name.toLowerCase().contains(q) ?? false) ||
            (area?.code.toLowerCase().contains(q) ?? false);
        if (!match) return false;
      }
      if (_viewMode == _OfficerViewMode.zones) return true;
      return switch (_filter) {
        _OfficerFilter.all => true,
        _OfficerFilter.active => o.isActive,
        _OfficerFilter.inactive => !o.isActive,
        _OfficerFilter.company => o.isActive && !o.usesOwnScooter,
        _OfficerFilter.own => o.usesOwnScooter,
        _OfficerFilter.low => o.mileageFactor <= 0.92,
        _OfficerFilter.high => o.mileageFactor >= 1.10,
      };
    }).toList();

    switch (_sort) {
      case _OfficerSort.empNo:
        list.sort((a, b) => a.employeeNo.compareTo(b.employeeNo));
      case _OfficerSort.factorDesc:
        list.sort((a, b) => b.mileageFactor.compareTo(a.mileageFactor));
      case _OfficerSort.estKmDesc:
        list.sort(
          (a, b) => _estDailyKm(state, b).compareTo(_estDailyKm(state, a)),
        );
    }
    return list;
  }

  void _handleZoneDrop(
    BuildContext context,
    AppState state,
    String officerId,
    String targetKey,
  ) {
    final o = state.officerById(officerId);
    if (o == null) return;

    Officer updated = o;
    String msg = '';

    if (_zoneGroup == _OfficerZoneGroup.status) {
      if (targetKey == 'company') {
        updated = o.copyWith(isActive: true, usesOwnScooter: false);
        msg = '${o.name} → 在職（配發公司車）';
      } else if (targetKey == 'own') {
        updated = o.copyWith(isActive: true, usesOwnScooter: true);
        msg = '${o.name} → 在職（自備電動車・免配公司車）';
      } else if (targetKey == 'inactive') {
        updated = o.copyWith(isActive: false);
        msg = '${o.name} → 已停用（離職／長假，不參與排班與配車）';
      }
    } else {
      if (targetKey == 'low') {
        updated = o.copyWith(mileageFactor: 0.86);
        msg = '${o.name} → 調整為省里程型 (0.86x)';
      } else if (targetKey == 'mid') {
        updated = o.copyWith(mileageFactor: 1.00);
        msg = '${o.name} → 調整為標準里程 (1.00x)';
      } else if (targetKey == 'high') {
        updated = o.copyWith(mileageFactor: 1.18);
        msg = '${o.name} → 調整為高里程型 (1.18x)';
      }
    }

    if (updated.isActive == o.isActive &&
        updated.usesOwnScooter == o.usesOwnScooter &&
        updated.mileageFactor == o.mileageFactor) {
      return;
    }

    state.updateOfficer(updated);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final list = _filteredOfficers(state);

    final activeCount = state.officers.where((o) => o.isActive).length;
    final inactiveCount = state.officers.length - activeCount;
    final ownCount = state.officers.where((o) => o.usesOwnScooter).length;
    final highCount =
        state.officers.where((o) => o.mileageFactor >= 1.10).length;
    final lowCount =
        state.officers.where((o) => o.mileageFactor <= 0.92).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 900;

        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: isDesktop
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _openOfficerEditor(context, state, null),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('新增人員'),
                ),
          body: Column(
            children: [
              // Full-width Top Control Bar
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
                    // Row 1: Mode switcher + Summary + Add button
                    Wrap(
                      alignment: isDesktop
                          ? WrapAlignment.spaceBetween
                          : WrapAlignment.start,
                      spacing: 10,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SelectablePill(
                              label: '人員方塊牆',
                              icon: Icons.grid_view_rounded,
                              selected: _viewMode == _OfficerViewMode.wall,
                              onTap: () => setState(
                                () => _viewMode = _OfficerViewMode.wall,
                              ),
                            ),
                            SelectablePill(
                              label: '分組看板（拖曳切換）',
                              icon: Icons.view_kanban_outlined,
                              selected: _viewMode == _OfficerViewMode.zones,
                              onTap: () => setState(
                                () => _viewMode = _OfficerViewMode.zones,
                              ),
                            ),
                            Text(
                              '共 ${state.officers.length} 人（在職 $activeCount · 停用 $inactiveCount · 自備車 $ownCount）· 省里程 $lowCount / 高里程 $highCount',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                        if (isDesktop)
                          FilledButton.icon(
                            onPressed: () =>
                                _openOfficerEditor(context, state, null),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.person_add_outlined, size: 17),
                            label: const Text('新增人員'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Row 2: Search + Sort + Filter Pills (or Zone group selector)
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
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              width: isDesktop ? 230 : double.infinity,
                              child: TextField(
                                decoration: const InputDecoration(
                                  hintText: '搜尋姓名、工號、常駐路段...',
                                  prefixIcon: Icon(Icons.search, size: 18),
                                ),
                                onChanged: (v) => setState(() => _search = v),
                              ),
                            ),
                            DropdownButton<_OfficerSort>(
                              value: _sort,
                              underline: const SizedBox.shrink(),
                              items: const [
                                DropdownMenuItem(
                                  value: _OfficerSort.empNo,
                                  child: Text(
                                    '排序：按工號',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: _OfficerSort.factorDesc,
                                  child: Text(
                                    '排序：里程係數由高到低',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: _OfficerSort.estKmDesc,
                                  child: Text(
                                    '排序：預估日里程由高到低',
                                    style: TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _sort = v);
                              },
                            ),
                            if (_viewMode == _OfficerViewMode.wall) ...[
                              SelectablePill(
                                label: '全部 (${state.officers.length})',
                                selected: _filter == _OfficerFilter.all,
                                onTap: () =>
                                    setState(() => _filter = _OfficerFilter.all),
                              ),
                              SelectablePill(
                                label: '在職 ($activeCount)',
                                selected: _filter == _OfficerFilter.active,
                                onTap: () => setState(
                                  () => _filter = _OfficerFilter.active,
                                ),
                              ),
                              if (inactiveCount > 0)
                                SelectablePill(
                                  label: '已停用 ($inactiveCount)',
                                  selected: _filter == _OfficerFilter.inactive,
                                  onTap: () => setState(
                                    () => _filter = _OfficerFilter.inactive,
                                  ),
                                ),
                              SelectablePill(
                                label: '配公司車',
                                selected: _filter == _OfficerFilter.company,
                                onTap: () => setState(
                                  () => _filter = _OfficerFilter.company,
                                ),
                              ),
                              SelectablePill(
                                label: '自備車 ($ownCount)',
                                selected: _filter == _OfficerFilter.own,
                                onTap: () =>
                                    setState(() => _filter = _OfficerFilter.own),
                              ),
                              SelectablePill(
                                label: '省里程',
                                selected: _filter == _OfficerFilter.low,
                                onTap: () =>
                                    setState(() => _filter = _OfficerFilter.low),
                              ),
                              SelectablePill(
                                label: '高里程',
                                selected: _filter == _OfficerFilter.high,
                                onTap: () =>
                                    setState(() => _filter = _OfficerFilter.high),
                              ),
                            ] else ...[
                              SelectablePill(
                                label: '依配車與在職狀態',
                                selected: _zoneGroup == _OfficerZoneGroup.status,
                                onTap: () => setState(
                                  () => _zoneGroup = _OfficerZoneGroup.status,
                                ),
                              ),
                              SelectablePill(
                                label: '依騎行里程習慣',
                                selected: _zoneGroup == _OfficerZoneGroup.habit,
                                onTap: () => setState(
                                  () => _zoneGroup = _OfficerZoneGroup.habit,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (isDesktop)
                          Text(
                            _viewMode == _OfficerViewMode.wall
                                ? '單日排休請至「多週區域排班」設定；此處僅管長期在職／離職停用'
                                : '直接把人員方塊拖曳到另一欄即可立即變更分類',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _viewMode == _OfficerViewMode.wall
                    ? _buildOfficerWall(
                        context,
                        state,
                        list,
                        availableWidth: width,
                        isDesktop: isDesktop,
                      )
                    : _buildOfficerZonesBoard(
                        context,
                        state,
                        list,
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

  Widget _buildOfficerWall(
    BuildContext context,
    AppState state,
    List<Officer> list, {
    required double availableWidth,
    required bool isDesktop,
  }) {
    if (list.isEmpty) {
      return const Center(child: Text('目前篩選條件下尚無開單人員'));
    }

    final pad = isDesktop ? 20.0 : 12.0;
    final innerWidth = (availableWidth - pad * 2).clamp(260.0, 2400.0);
    const spacing = 10.0;
    final int cols;
    if (innerWidth >= 1160) {
      cols = 4;
    } else if (innerWidth >= 820) {
      cols = 3;
    } else if (innerWidth >= 520) {
      cols = 2;
    } else {
      cols = 1;
    }
    final tileWidth =
        ((innerWidth - spacing * (cols - 1)) / cols).clamp(220.0, 900.0);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 14, pad, isDesktop ? 24 : 84),
      child: Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final o in list)
            SizedBox(
              width: cols == 1 ? innerWidth : tileWidth,
              child: _buildOfficerTile(context, state, o, draggable: false),
            ),
        ],
      ),
    );
  }

  Widget _buildOfficerZonesBoard(
    BuildContext context,
    AppState state,
    List<Officer> list, {
    required double availableWidth,
    required bool isDesktop,
  }) {
    final columns = _zoneGroup == _OfficerZoneGroup.status
        ? [
            (
              key: 'company',
              title: '配發公司車（在職）',
              accent: const Color(0xFF1A56DB),
              items: list.where((o) => o.isActive && !o.usesOwnScooter).toList(),
            ),
            (
              key: 'own',
              title: '自備電動車（免配公司車）',
              accent: const Color(0xFF0F766E),
              items: list.where((o) => o.isActive && o.usesOwnScooter).toList(),
            ),
            (
              key: 'inactive',
              title: '已停用（離職／長假）',
              accent: const Color(0xFF64748B),
              items: list.where((o) => !o.isActive).toList(),
            ),
          ]
        : [
            (
              key: 'low',
              title: '省里程型（≤ 0.92x）',
              accent: const Color(0xFF16A34A),
              items: list.where((o) => o.mileageFactor <= 0.92).toList(),
            ),
            (
              key: 'mid',
              title: '標準里程型（0.93–1.09x）',
              accent: const Color(0xFF1A56DB),
              items: list
                  .where(
                    (o) => o.mileageFactor > 0.92 && o.mileageFactor < 1.10,
                  )
                  .toList(),
            ),
            (
              key: 'high',
              title: '高里程型（≥ 1.10x）',
              accent: const Color(0xFFD97706),
              items: list.where((o) => o.mileageFactor >= 1.10).toList(),
            ),
          ];

    final pad = isDesktop ? 20.0 : 12.0;
    final innerWidth = (availableWidth - pad * 2).clamp(260.0, 2400.0);
    const spacing = 12.0;
    final cols = innerWidth >= 900 ? 3 : 1;
    final colWidth =
        ((innerWidth - spacing * (cols - 1)) / cols).clamp(260.0, 900.0);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 14, pad, isDesktop ? 24 : 84),
      child: Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final c in columns)
            SizedBox(
              width: cols == 1 ? innerWidth : colWidth,
              child: DragTarget<String>(
                onWillAcceptWithDetails: (_) => true,
                onAcceptWithDetails: (details) =>
                    _handleZoneDrop(context, state, details.data, c.key),
                builder: (context, candidateData, rejectedData) {
                  final isHover = candidateData.isNotEmpty;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    constraints: const BoxConstraints(minHeight: 240),
                    decoration: BoxDecoration(
                      color: isHover ? const Color(0xFFEFF6FF) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isHover
                            ? const Color(0xFF1A56DB)
                            : Colors.grey.shade200,
                        width: isHover ? 1.8 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: c.accent,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(11),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      c.title,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${c.items.length} 人',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 16),
                              if (c.items.isEmpty)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 28),
                                  child: Center(
                                    child: Text(
                                      '可將人員方塊拖曳至此欄',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade500,
                                      ),
                                    ),
                                  ),
                                )
                              else
                                Column(
                                  children: [
                                    for (final o in c.items)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 8),
                                        child: _buildOfficerTile(
                                          context,
                                          state,
                                          o,
                                          draggable: true,
                                        ),
                                      ),
                                  ],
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
    );
  }

  Widget _buildOfficerTile(
    BuildContext context,
    AppState state,
    Officer o, {
    required bool draggable,
  }) {
    final defaultArea = state.areaById(o.defaultAreaId);
    final estKm = defaultArea == null ? null : o.estimateDailyKm(defaultArea);
    final (badgeBg, badgeFg, _) = _habitPalette(o);
    final accent = _tileAccent(o);

    Widget buildCard({required bool interactive}) {
      return Opacity(
        opacity: o.isActive ? 1.0 : 0.65,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: Colors.grey.shade200),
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
                  // Row 1: EmpNo + Name + Active status toggle pill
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
                          o.employeeNo,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1A56DB),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          o.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            decoration:
                                o.isActive ? null : TextDecoration.lineThrough,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Tooltip(
                        message: o.isActive
                            ? '在職中（點此停用；若為單日請假請至排班頁設定）'
                            : '已停用（離職／長假，點此恢復在職）',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: interactive
                              ? () => state.toggleOfficerActive(o.id)
                              : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: o.isActive
                                  ? const Color(0xFFDCFCE7)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: o.isActive
                                    ? const Color(0xFF86EFAC)
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Text(
                              o.isActive ? '● 在職' : '○ 停用',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: o.isActive
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  // Row 2: Default Area + Est daily km
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                defaultArea == null
                                    ? '未設預設常駐區域'
                                    : '[${defaultArea.code}] ${defaultArea.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              if (defaultArea != null)
                                Text(
                                  '距${state.ruleConfig.companyAddress} ${defaultArea.distanceFromCompanyKm.toStringAsFixed(1)} km · ${defaultArea.district}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (estKm != null) ...[
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${estKm.toStringAsFixed(1)} km',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              Text(
                                '預估／日',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 7),
                  // Row 3: Habit badge + Own scooter toggle + Edit button
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${o.habitLabel} ${o.mileageFactor.toStringAsFixed(2)}x',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: badgeFg,
                                ),
                              ),
                            ),
                            Tooltip(
                              message: '點此切換「公司車／自備電動車」',
                              child: InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: interactive
                                    ? () => state.toggleOfficerOwnScooter(o.id)
                                    : null,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: o.usesOwnScooter
                                        ? const Color(0xFFE6F7F2)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: o.usesOwnScooter
                                          ? const Color(0xFF99F6E4)
                                          : Colors.grey.shade300,
                                    ),
                                  ),
                                  child: Text(
                                    o.usesOwnScooter ? '自備車' : '公司車',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: o.usesOwnScooter
                                          ? const Color(0xFF0F766E)
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (draggable)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.drag_indicator,
                            size: 16,
                            color: Colors.grey.shade400,
                          ),
                        ),
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: interactive
                            ? () => _openOfficerEditor(context, state, o)
                            : null,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: const Text(
                            '編輯',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF334155),
                            ),
                          ),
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

    if (!draggable) return buildCard(interactive: true);

    return Draggable<String>(
      data: o.id,
      feedback: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(width: 280, child: buildCard(interactive: false)),
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: buildCard(interactive: false),
      ),
      child: buildCard(interactive: true),
    );
  }

  Future<void> _openOfficerEditor(
    BuildContext context,
    AppState state,
    Officer? existing,
  ) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final empCtrl = TextEditingController(
      text: existing?.employeeNo ??
          'OP-${(state.officers.length + 1).toString().padLeft(2, '0')}',
    );
    var factor = existing?.mileageFactor ?? 1.0;
    var defaultAreaId = existing?.defaultAreaId ?? state.areas.first.id;
    var usesOwnScooter = existing?.usesOwnScooter ?? false;
    var isActive = existing?.isActive ?? true;

    final result = await showDialog<Officer>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: Text(existing == null ? '新增開單員' : '編輯 ${existing.name}'),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: '姓名'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: empCtrl,
                        decoration: const InputDecoration(labelText: '工號'),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '個人騎行里程係數：${factor.toStringAsFixed(2)}x（同路段不同人騎行里程差異）',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                      Slider(
                        value: factor,
                        min: 0.75,
                        max: 1.40,
                        divisions: 65,
                        label: '${factor.toStringAsFixed(2)}x',
                        onChanged: (v) => setModalState(
                          () => factor = double.parse(v.toStringAsFixed(2)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: state.areas.any((a) => a.id == defaultAreaId)
                            ? defaultAreaId
                            : state.areas.first.id,
                        decoration: const InputDecoration(labelText: '預設常駐區域'),
                        items: state.areas
                            .map(
                              (a) => DropdownMenuItem(
                                value: a.id,
                                child: Text(
                                  '[${a.code}] ${a.name} (${a.distanceFromCompanyKm.toStringAsFixed(1)}km)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModalState(() => defaultAreaId = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          '騎自備電動車（免配公司車）',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          '開啟後仍會參與區域排班，但不列入每日公司車自動配對',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        value: usesOwnScooter,
                        onChanged: (v) =>
                            setModalState(() => usesOwnScooter = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          '在職狀態（關閉＝離職／長假停用）',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          '單日排休或請假請至「多週區域排班」設定，不需關閉此開關',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        value: isActive,
                        onChanged: (v) => setModalState(() => isActive = v),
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
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    Navigator.of(context).pop(
                      Officer(
                        id: existing?.id ??
                            'officer_${DateTime.now().millisecondsSinceEpoch}',
                        employeeNo: empCtrl.text.trim().isEmpty
                            ? 'OP-NEW'
                            : empCtrl.text.trim(),
                        name: name,
                        mileageFactor: factor,
                        defaultAreaId: defaultAreaId,
                        isActive: isActive,
                        usesOwnScooter: usesOwnScooter,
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
    empCtrl.dispose();

    if (result != null) {
      if (existing == null) {
        state.addOfficer(result);
      } else {
        state.updateOfficer(result);
      }
    }
  }
}
