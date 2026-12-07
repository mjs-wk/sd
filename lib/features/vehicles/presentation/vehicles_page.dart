import 'package:flutter/material.dart';

import '../../../core/models/scooter.dart';
import '../../../core/services/app_state.dart';
import '../../../core/widgets/status_widgets.dart';

enum _GarageViewMode { wall, zones, checkin }

enum _VehicleFilter { all, modelE, modelHong, modelGo, modelHua, lowGo, highKm, maint }

enum _VehicleSort { plate, batteryAsc, mileageDesc }

class VehiclesPage extends StatefulWidget {
  const VehiclesPage({super.key});

  @override
  State<VehiclesPage> createState() => _VehiclesPageState();
}

class _VehiclesPageState extends State<VehiclesPage> {
  _GarageViewMode _viewMode = _GarageViewMode.wall;
  _VehicleFilter _filter = _VehicleFilter.all;
  _VehicleSort _sort = _VehicleSort.plate;
  String _search = '';

  // Session check-in tracker for Mode C (收班極速盤點)
  final Set<String> _checkedIds = {};
  final Map<String, double> _addedTodayKm = {};

  Color _modelAccent(ScooterModelType type) => switch (type) {
        ScooterModelType.modelE => const Color(0xFF1D4ED8),
        ScooterModelType.modelHong => const Color(0xFF7E22CE),
        ScooterModelType.modelGo => const Color(0xFFC2410C),
        ScooterModelType.modelHua => const Color(0xFF0F766E),
      };

  bool _isLowRestricted(Scooter s, int lowThreshold) =>
      s.status == ScooterStatus.available &&
      s.modelType.isSwapRestricted &&
      s.batteryBars <= lowThreshold;

  bool _isHighKm(Scooter s, double quotaKm) =>
      s.status == ScooterStatus.available && s.monthlyMileageKm >= quotaKm * 0.85;

  List<Scooter> _filteredScooters(AppState state) {
    final config = state.ruleConfig;
    final q = _search.trim().toLowerCase();

    final list = state.scooters.where((s) {
      if (q.isNotEmpty) {
        final match = s.plateNumber.toLowerCase().contains(q) ||
            s.modelType.label.toLowerCase().contains(q) ||
            s.modelType.shortLabel.toLowerCase().contains(q);
        if (!match) return false;
      }
      return switch (_filter) {
        _VehicleFilter.all => true,
        _VehicleFilter.modelE =>
          s.modelType == ScooterModelType.modelE && s.status == ScooterStatus.available,
        _VehicleFilter.modelHong =>
          s.modelType == ScooterModelType.modelHong && s.status == ScooterStatus.available,
        _VehicleFilter.modelGo =>
          s.modelType == ScooterModelType.modelGo && s.status == ScooterStatus.available,
        _VehicleFilter.modelHua =>
          s.modelType == ScooterModelType.modelHua && s.status == ScooterStatus.available,
        _VehicleFilter.lowGo =>
          _isLowRestricted(s, config.restrictedLowBatteryThreshold),
        _VehicleFilter.highKm => _isHighKm(s, config.monthlyQuotaKm),
        _VehicleFilter.maint => s.status == ScooterStatus.maintenance,
      };
    }).toList();

    switch (_sort) {
      case _VehicleSort.plate:
        list.sort((a, b) => a.plateNumber.compareTo(b.plateNumber));
      case _VehicleSort.batteryAsc:
        list.sort((a, b) {
          final ba = a.modelType.isCompanyBattery ? 99 : a.batteryBars;
          final bb = b.modelType.isCompanyBattery ? 99 : b.batteryBars;
          return ba.compareTo(bb);
        });
      case _VehicleSort.mileageDesc:
        list.sort((a, b) => b.monthlyMileageKm.compareTo(a.monthlyMileageKm));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final config = state.ruleConfig;
    final list = _filteredScooters(state);

    final countE =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelE).length;
    final countHong =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelHong).length;
    final countGo =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelGo).length;
    final countHua =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelHua).length;
    final lowGoCount = state.scooters
        .where((s) => _isLowRestricted(s, config.restrictedLowBatteryThreshold))
        .length;
    final highKmCount =
        state.scooters.where((s) => _isHighKm(s, config.monthlyQuotaKm)).length;
    final maintCount =
        state.scooters.where((s) => s.status == ScooterStatus.maintenance).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 900;

        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: isDesktop
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _openScooterEditor(context, state, null),
                  icon: const Icon(Icons.add),
                  label: const Text('新增機車'),
                ),
          body: Column(
            children: [
              // Top Garage Control Bar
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row 1: Mode switcher + Add button
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SelectablePill(
                          label: '車位方塊牆',
                          icon: Icons.grid_view_rounded,
                          selected: _viewMode == _GarageViewMode.wall,
                          onTap: () => setState(() => _viewMode = _GarageViewMode.wall),
                        ),
                        SelectablePill(
                          label: '分區車庫（拖曳報修）',
                          icon: Icons.view_kanban_outlined,
                          selected: _viewMode == _GarageViewMode.zones,
                          onTap: () => setState(() => _viewMode = _GarageViewMode.zones),
                        ),
                        SelectablePill(
                          label: '收班極速盤點',
                          icon: Icons.fact_check_outlined,
                          selected: _viewMode == _GarageViewMode.checkin,
                          onTap: () =>
                              setState(() => _viewMode = _GarageViewMode.checkin),
                        ),
                        if (isDesktop)
                          FilledButton.icon(
                            onPressed: () => _openScooterEditor(context, state, null),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.add, size: 17),
                            label: const Text('新增機車'),
                          ),
                        Text(
                          '共 ${state.scooters.length} 台（可用 ${state.availableScooterCount} 台）· EZ1 $countE / 宏 $countHong / GO $countGo / 中華 $countHua',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Row 2: Search + Sort + Filter Pills
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: isDesktop ? 220 : 180,
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: '搜尋車牌或車型...',
                              prefixIcon: Icon(Icons.search, size: 18),
                            ),
                            onChanged: (v) => setState(() => _search = v),
                          ),
                        ),
                        DropdownButton<_VehicleSort>(
                          value: _sort,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(
                              value: _VehicleSort.plate,
                              child: Text('排序：按車牌', style: TextStyle(fontSize: 12.5)),
                            ),
                            DropdownMenuItem(
                              value: _VehicleSort.batteryAsc,
                              child:
                                  Text('排序：電量由低到高', style: TextStyle(fontSize: 12.5)),
                            ),
                            DropdownMenuItem(
                              value: _VehicleSort.mileageDesc,
                              child:
                                  Text('排序：里程由高到低', style: TextStyle(fontSize: 12.5)),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _sort = v);
                          },
                        ),
                        if (_viewMode != _GarageViewMode.zones) ...[
                          SelectablePill(
                            label: '全部 (${state.scooters.length})',
                            selected: _filter == _VehicleFilter.all,
                            onTap: () => setState(() => _filter = _VehicleFilter.all),
                          ),
                          SelectablePill(
                            label: 'EZ1 ($countE)',
                            selected: _filter == _VehicleFilter.modelE,
                            onTap: () => setState(() => _filter = _VehicleFilter.modelE),
                          ),
                          SelectablePill(
                            label: '宏 ($countHong)',
                            selected: _filter == _VehicleFilter.modelHong,
                            onTap: () =>
                                setState(() => _filter = _VehicleFilter.modelHong),
                          ),
                          SelectablePill(
                            label: 'GO ($countGo)',
                            selected: _filter == _VehicleFilter.modelGo,
                            onTap: () => setState(() => _filter = _VehicleFilter.modelGo),
                          ),
                          SelectablePill(
                            label: '中華 ($countHua)',
                            selected: _filter == _VehicleFilter.modelHua,
                            onTap: () =>
                                setState(() => _filter = _VehicleFilter.modelHua),
                          ),
                          SelectablePill(
                            label: 'GO低電 ($lowGoCount)',
                            selected: _filter == _VehicleFilter.lowGo,
                            onTap: () => setState(() => _filter = _VehicleFilter.lowGo),
                          ),
                          SelectablePill(
                            label: '高里程 ($highKmCount)',
                            selected: _filter == _VehicleFilter.highKm,
                            onTap: () => setState(() => _filter = _VehicleFilter.highKm),
                          ),
                          SelectablePill(
                            label: '維修中 ($maintCount)',
                            selected: _filter == _VehicleFilter.maint,
                            onTap: () => setState(() => _filter = _VehicleFilter.maint),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Workspace body
              Expanded(
                child: switch (_viewMode) {
                  _GarageViewMode.wall => _buildTileWall(context, state, list, width),
                  _GarageViewMode.zones => _buildGarageZones(context, state, width),
                  _GarageViewMode.checkin =>
                    _buildFastCheckin(context, state, list, width),
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================== MODE A: GARAGE TILE WALL ====================
  Widget _buildTileWall(
    BuildContext context,
    AppState state,
    List<Scooter> list,
    double width,
  ) {
    if (list.isEmpty) {
      return const Center(child: Text('目前篩選條件下無符合的機車'));
    }

    final config = state.ruleConfig;
    final cols = width >= 1320
        ? 5
        : width >= 1020
            ? 4
            : width >= 680
                ? 3
                : 2;

    return GridView.builder(
      padding: EdgeInsets.fromLTRB(
        width >= 900 ? 20 : 12,
        14,
        width >= 900 ? 20 : 12,
        width >= 900 ? 20 : 88,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: 158,
      ),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final s = list[index];
        final isMaint = s.status == ScooterStatus.maintenance;
        final lowAlert = _isLowRestricted(s, config.restrictedLowBatteryThreshold);
        final accent = isMaint ? Colors.grey : _modelAccent(s.modelType);

        return Material(
          color: isMaint ? Colors.grey.shade100 : Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openScooterEditor(context, state, s),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: lowAlert
                      ? const Color(0xFFDC2626)
                      : isMaint
                          ? Colors.grey.shade300
                          : Colors.grey.shade200,
                  width: lowAlert ? 1.5 : 1.0,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top color stripe by model
                    Container(height: 4, color: accent),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(11, 8, 11, 9),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Plate + Maintenance quick button
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    s.plateNumber,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: isMaint
                                          ? Colors.grey.shade500
                                          : const Color(0xFF0F172A),
                                      decoration: isMaint
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => state.toggleScooterStatus(s.id),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isMaint
                                          ? const Color(0xFFDCFCE7)
                                          : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isMaint
                                            ? const Color(0xFF86EFAC)
                                            : Colors.grey.shade300,
                                      ),
                                    ),
                                    child: Text(
                                      isMaint ? '復用' : '報修',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isMaint
                                            ? const Color(0xFF15803D)
                                            : Colors.grey.shade700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            // Model badge + low alert
                            Row(
                              children: [
                                Flexible(
                                  child: ModelBadge(modelType: s.modelType),
                                ),
                                if (lowAlert) ...[
                                  const SizedBox(width: 4),
                                  const Text(
                                    '限近',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFDC2626),
                                    ),
                                  ),
                                ] else if (isMaint) ...[
                                  const SizedBox(width: 4),
                                  const Text(
                                    '維修',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFDC2626),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            // Battery bars (hidden for 中華 company-charged scooters)
                            if (s.modelType.isCompanyBattery)
                              const CompanyBatteryTag()
                            else
                              BatteryBarsIndicator(
                                bars: s.batteryBars,
                                isRestrictedModel: s.modelType.isSwapRestricted,
                                lowThreshold: config.restrictedLowBatteryThreshold,
                                onChanged: (bars) =>
                                    state.updateScooterBattery(s.id, bars),
                              ),
                            // Monthly mileage bar
                            MileageProgressBar(
                              currentKm: s.monthlyMileageKm,
                              quotaKm: config.monthlyQuotaKm,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ==================== MODE B: GARAGE ZONES (DRAG TO MAINTENANCE) ====================
  Widget _buildGarageZones(
    BuildContext context,
    AppState state,
    double width,
  ) {
    final q = _search.trim().toLowerCase();
    bool matches(Scooter s) =>
        q.isEmpty ||
        s.plateNumber.toLowerCase().contains(q) ||
        s.modelType.label.toLowerCase().contains(q);

    final active = state.scooters
        .where((s) => s.status == ScooterStatus.available && matches(s))
        .toList();
    final maint = state.scooters
        .where((s) => s.status == ScooterStatus.maintenance && matches(s))
        .toList();

    final goList = active
        .where((s) => s.modelType == ScooterModelType.modelGo)
        .toList()
      ..sort((a, b) => a.batteryBars.compareTo(b.batteryBars));
    final eList = active.where((s) => s.modelType == ScooterModelType.modelE).toList();
    final hongList =
        active.where((s) => s.modelType == ScooterModelType.modelHong).toList();
    final huaList =
        active.where((s) => s.modelType == ScooterModelType.modelHua).toList();

    final zones = [
      _buildZoneColumn(
        context,
        state: state,
        title: 'GO 新車型',
        subtitle: '10-16點換電 · 低電置頂',
        accent: const Color(0xFFC2410C),
        scooters: goList,
        targetStatus: ScooterStatus.available,
      ),
      _buildZoneColumn(
        context,
        state: state,
        title: 'EZ1 車型',
        subtitle: '全時段隨時換電',
        accent: const Color(0xFF1D4ED8),
        scooters: eList,
        targetStatus: ScooterStatus.available,
      ),
      _buildZoneColumn(
        context,
        state: state,
        title: '宏 車型',
        subtitle: '全時段隨時換電',
        accent: const Color(0xFF7E22CE),
        scooters: hongList,
        targetStatus: ScooterStatus.available,
      ),
      _buildZoneColumn(
        context,
        state: state,
        title: '中華 舊車型',
        subtitle: '公司充飽 · 免統計電量',
        accent: const Color(0xFF0F766E),
        scooters: huaList,
        targetStatus: ScooterStatus.available,
      ),
      _buildZoneColumn(
        context,
        state: state,
        title: '維修／保養停用區',
        subtitle: '拖入此區即停用配車',
        accent: const Color(0xFFDC2626),
        scooters: maint,
        targetStatus: ScooterStatus.maintenance,
      ),
    ];

    if (width >= 1060) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < zones.length; i++) ...[
              Expanded(child: zones[i]),
              if (i != zones.length - 1) const SizedBox(width: 10),
            ],
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 84),
      itemCount: zones.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => SizedBox(height: 320, child: zones[i]),
    );
  }

  Widget _buildZoneColumn(
    BuildContext context,
    {
    required AppState state,
    required String title,
    required String subtitle,
    required Color accent,
    required List<Scooter> scooters,
    required ScooterStatus targetStatus,
  }) {
    final config = state.ruleConfig;

    return DragTarget<Scooter>(
      onWillAcceptWithDetails: (details) => details.data.status != targetStatus,
      onAcceptWithDetails: (details) {
        final s = details.data;
        state.setScooterStatus(s.id, targetStatus);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text(
              targetStatus == ScooterStatus.maintenance
                  ? '${s.plateNumber} 已移至維修停用區（排除配車）'
                  : '${s.plateNumber} 已恢復可用並回歸車隊',
            ),
          ),
        );
      },
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        return Container(
          decoration: BoxDecoration(
            color: isHovering ? accent.withValues(alpha: 0.08) : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isHovering ? accent : Colors.grey.shade200,
              width: isHovering ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.07),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                  border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            subtitle,
                            style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: accent.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        '${scooters.length}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: scooters.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            targetStatus == ScooterStatus.maintenance
                                ? '目前無維修車輛\n可拖曳任一機車方塊至此停用'
                                : '尚無車輛',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11.5, color: Colors.grey.shade500),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(8),
                        itemCount: scooters.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 7),
                        itemBuilder: (context, index) {
                          final s = scooters[index];
                          final lowAlert =
                              _isLowRestricted(s, config.restrictedLowBatteryThreshold);

                          final cardChild = Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: lowAlert
                                    ? const Color(0xFFDC2626)
                                    : Colors.grey.shade200,
                                width: lowAlert ? 1.3 : 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      s.plateNumber,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${s.monthlyMileageKm.toStringAsFixed(0)}km',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (s.modelType.isCompanyBattery)
                                      const Flexible(
                                        child: CompanyBatteryTag(compact: true),
                                      )
                                    else
                                      Expanded(
                                        child: BatteryBarsIndicator(
                                          bars: s.batteryBars,
                                          isRestrictedModel: s.modelType.isSwapRestricted,
                                          lowThreshold:
                                              config.restrictedLowBatteryThreshold,
                                          onChanged: (bars) =>
                                              state.updateScooterBattery(s.id, bars),
                                        ),
                                      ),
                                    if (lowAlert)
                                      const Text(
                                        '限近',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFDC2626),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          );

                          return Draggable<Scooter>(
                            data: s,
                            feedback: Material(
                              elevation: 6,
                              borderRadius: BorderRadius.circular(9),
                              child: SizedBox(width: 190, child: cardChild),
                            ),
                            childWhenDragging: Opacity(opacity: 0.35, child: cardChild),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: () => _openScooterEditor(context, state, s),
                              child: cardChild,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================== MODE C: FAST END-OF-DAY CHECK-IN ====================
  Widget _buildFastCheckin(
    BuildContext context,
    AppState state,
    List<Scooter> list,
    double width,
  ) {
    final config = state.ruleConfig;
    final activeVisible =
        list.where((s) => s.status == ScooterStatus.available).toList();
    final totalActive = state.availableScooterCount;
    final checkedCount = state.scooters
        .where((s) => s.status == ScooterStatus.available && _checkedIds.contains(s.id))
        .length;
    final progress = totalActive == 0 ? 0.0 : checkedCount / totalActive;

    final cols = width >= 1120
        ? 3
        : width >= 700
            ? 2
            : 1;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            width >= 900 ? 20 : 12,
            12,
            width >= 900 ? 20 : 12,
            4,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                    Expanded(
                      child: Text(
                        '傍晚收班盤點進度：已點檢 $checkedCount / $totalActive 台（${(progress * 100).round()}%）',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _checkedIds.clear();
                          _addedTodayKm.clear();
                        });
                      },
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('重置盤點勾選'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: Colors.grey.shade200,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: EdgeInsets.fromLTRB(
              width >= 900 ? 20 : 12,
              10,
              width >= 900 ? 20 : 12,
              width >= 900 ? 20 : 88,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 112,
            ),
            itemCount: activeVisible.length,
            itemBuilder: (context, index) {
              final s = activeVisible[index];
              final checked = _checkedIds.contains(s.id);
              final added = _addedTodayKm[s.id] ?? 0.0;

              return Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: checked ? const Color(0xFFEFF6FF) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: checked ? const Color(0xFF2563EB) : Colors.grey.shade200,
                    width: checked ? 1.4 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() {
                              if (checked) {
                                _checkedIds.remove(s.id);
                              } else {
                                _checkedIds.add(s.id);
                              }
                            });
                          },
                          child: Icon(
                            checked
                                ? Icons.check_box
                                : Icons.check_box_outline_blank,
                            size: 20,
                            color: checked ? const Color(0xFF1A56DB) : Colors.grey,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s.plateNumber,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 6),
                        ModelBadge(modelType: s.modelType, compact: true),
                        const Spacer(),
                        Text(
                          '${added > 0 ? '+${added.toStringAsFixed(0)} · ' : ''}${s.monthlyMileageKm.toStringAsFixed(0)}km',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (s.modelType.isCompanyBattery)
                          const Flexible(
                            child: CompanyBatteryTag(compact: true),
                          )
                        else
                          Expanded(
                            child: BatteryBarsIndicator(
                              bars: s.batteryBars,
                              isRestrictedModel: s.modelType.isSwapRestricted,
                              lowThreshold: config.restrictedLowBatteryThreshold,
                              onChanged: (bars) {
                                state.updateScooterBattery(s.id, bars);
                                setState(() => _checkedIds.add(s.id));
                              },
                            ),
                          ),
                        for (final delta in const [25.0, 35.0, 45.0]) ...[
                          const SizedBox(width: 4),
                          OutlinedButton(
                            onPressed: () {
                              state.addScooterMileage(s.id, delta);
                              setState(() {
                                _checkedIds.add(s.id);
                                _addedTodayKm[s.id] = (_addedTodayKm[s.id] ?? 0) + delta;
                              });
                            },
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 7),
                              minimumSize: const Size(44, 28),
                            ),
                            child: Text(
                              '+${delta.toInt()}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _openScooterEditor(
    BuildContext context,
    AppState state,
    Scooter? existing,
  ) async {
    final plateCtrl = TextEditingController(
      text: existing?.plateNumber ?? 'EMA-${1001 + state.scooters.length}',
    );
    final monthlyCtrl = TextEditingController(
      text: (existing?.monthlyMileageKm ?? 0).toStringAsFixed(1),
    );
    final odoCtrl = TextEditingController(
      text: (existing?.totalOdometerKm ?? 0).toStringAsFixed(1),
    );
    var modelType = existing?.modelType ?? ScooterModelType.modelGo;
    var battery = existing?.batteryBars ?? 5;

    final result = await showDialog<Scooter>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: Text(existing == null ? '新增機車' : '編輯機車 ${existing.plateNumber}'),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: plateCtrl,
                      decoration: const InputDecoration(labelText: '車牌號碼'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ScooterModelType>(
                      initialValue: modelType,
                      decoration: const InputDecoration(labelText: '車型與換電類型'),
                      items: ScooterModelType.values
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text('${t.label}（${t.swapWindowText}）'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => modelType = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: monthlyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: '本月累計里程 (km)'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: odoCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: '總里程表讀數 (km)'),
                    ),
                    const SizedBox(height: 12),
                    if (modelType.isCompanyBattery)
                      const CompanyBatteryTag()
                    else ...[
                      const Text('剩餘電量（滿電 5 格）：', style: TextStyle(fontSize: 12.5)),
                      const SizedBox(height: 6),
                      BatteryBarsIndicator(
                        bars: battery,
                        isRestrictedModel: modelType.isSwapRestricted,
                        onChanged: (b) => setModalState(() => battery = b),
                      ),
                    ],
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
                    final plate = plateCtrl.text.trim();
                    if (plate.isEmpty) return;
                    final mKm = double.tryParse(monthlyCtrl.text.trim()) ?? 0.0;
                    final oKm = double.tryParse(odoCtrl.text.trim()) ?? mKm;
                    Navigator.of(context).pop(
                      Scooter(
                        id: existing?.id ??
                            'scooter_${DateTime.now().millisecondsSinceEpoch}',
                        plateNumber: plate,
                        modelType: modelType,
                        batteryBars: battery,
                        monthlyMileageKm: mKm,
                        monthlyQuotaKm: state.ruleConfig.monthlyQuotaKm,
                        totalOdometerKm: oKm,
                        status: existing?.status ?? ScooterStatus.available,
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

    plateCtrl.dispose();
    monthlyCtrl.dispose();
    odoCtrl.dispose();

    if (result != null) {
      if (existing == null) {
        state.addScooter(result);
      } else {
        state.updateScooter(result);
      }
    }
  }
}
