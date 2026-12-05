import 'package:flutter/material.dart';

import '../../../core/models/scooter.dart';
import '../../../core/services/app_state.dart';
import '../../../core/widgets/status_widgets.dart';

enum _VehicleSort { plate, batteryAsc, mileageDesc }

class VehiclesPage extends StatefulWidget {
  const VehiclesPage({super.key});

  @override
  State<VehiclesPage> createState() => _VehiclesPageState();
}

class _VehiclesPageState extends State<VehiclesPage> {
  ScooterModelType? _modelFilter;
  _VehicleSort _sort = _VehicleSort.plate;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final config = state.ruleConfig;

    final list = state.scooters.where((s) {
      if (_modelFilter != null && s.modelType != _modelFilter) return false;
      if (_search.trim().isNotEmpty) {
        final q = _search.trim().toLowerCase();
        return s.plateNumber.toLowerCase().contains(q) ||
            s.modelType.label.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    switch (_sort) {
      case _VehicleSort.plate:
        list.sort((a, b) => a.plateNumber.compareTo(b.plateNumber));
      case _VehicleSort.batteryAsc:
        list.sort((a, b) => a.batteryBars.compareTo(b.batteryBars));
      case _VehicleSort.mileageDesc:
        list.sort((a, b) => b.monthlyMileageKm.compareTo(a.monthlyMileageKm));
    }

    final countE =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelE).length;
    final countHong =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelHong).length;
    final countGo =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelGo).length;
    final countHua =
        state.scooters.where((s) => s.modelType == ScooterModelType.modelHua).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '共 ${state.scooters.length} 台（可用 ${state.availableScooterCount} 台）· E $countE / 宏 $countHong / GO $countGo / 華 $countHua · 點擊格數可直接調整電量',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                          ),
                        ),
                        if (isDesktop)
                          FilledButton.icon(
                            onPressed: () => _openScooterEditor(context, state, null),
                            icon: const Icon(Icons.add, size: 17),
                            label: const Text('新增機車'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (isDesktop)
                      Row(
                        children: [
                          SizedBox(
                            width: 280,
                            child: TextField(
                              decoration: const InputDecoration(
                                hintText: '搜尋車牌號碼或車型...',
                                prefixIcon: Icon(Icons.search, size: 18),
                              ),
                              onChanged: (v) => setState(() => _search = v),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SelectablePill(
                            label: '全部車型',
                            selected: _modelFilter == null,
                            onTap: () => setState(() => _modelFilter = null),
                          ),
                          const SizedBox(width: 6),
                          for (final type in ScooterModelType.values) ...[
                            SelectablePill(
                              label: type.shortLabel,
                              selected: _modelFilter == type,
                              onTap: () => setState(() => _modelFilter = type),
                            ),
                            const SizedBox(width: 6),
                          ],
                          const Spacer(),
                          DropdownButton<_VehicleSort>(
                            value: _sort,
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(value: _VehicleSort.plate, child: Text('排序：按車牌')),
                              DropdownMenuItem(
                                value: _VehicleSort.batteryAsc,
                                child: Text('排序：電量由低到高'),
                              ),
                              DropdownMenuItem(
                                value: _VehicleSort.mileageDesc,
                                child: Text('排序：本月里程由高到低'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _sort = v);
                            },
                          ),
                        ],
                      )
                    else ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              decoration: const InputDecoration(
                                hintText: '搜尋車牌號碼或車型...',
                                prefixIcon: Icon(Icons.search, size: 18),
                              ),
                              onChanged: (v) => setState(() => _search = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          DropdownButton<_VehicleSort>(
                            value: _sort,
                            underline: const SizedBox.shrink(),
                            items: const [
                              DropdownMenuItem(value: _VehicleSort.plate, child: Text('按車牌')),
                              DropdownMenuItem(
                                value: _VehicleSort.batteryAsc,
                                child: Text('電量由低到高'),
                              ),
                              DropdownMenuItem(
                                value: _VehicleSort.mileageDesc,
                                child: Text('本月里程由高到低'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _sort = v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            SelectablePill(
                              label: '全部車型',
                              selected: _modelFilter == null,
                              onTap: () => setState(() => _modelFilter = null),
                            ),
                            const SizedBox(width: 6),
                            for (final type in ScooterModelType.values) ...[
                              SelectablePill(
                                label: type.shortLabel,
                                selected: _modelFilter == type,
                                onTap: () => setState(() => _modelFilter = type),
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
                child: isDesktop
                    ? _buildDesktopFleetTable(context, state, list)
                    : _buildMobileFleetCards(context, state, list, config),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDesktopFleetTable(
    BuildContext context,
    AppState state,
    List<Scooter> list,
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
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
              ),
              child: const Row(
                children: [
                  SizedBox(width: 120, child: Text('車牌號碼', style: _vehThStyle)),
                  Expanded(flex: 18, child: Text('車型與換電時段', style: _vehThStyle)),
                  Expanded(flex: 18, child: Text('剩餘電量（點擊格數修改）', style: _vehThStyle)),
                  Expanded(flex: 24, child: Text('本月累計里程 / 1,600 km', style: _vehThStyle)),
                  SizedBox(width: 110, child: Text('總表里程', style: _vehThStyle)),
                  SizedBox(width: 96, child: Text('可用狀態', style: _vehThStyle)),
                  SizedBox(
                    width: 60,
                    child: Text('編輯', style: _vehThStyle, textAlign: TextAlign.right),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final s = list[index];
                  final isMaintenance = s.status == ScooterStatus.maintenance;
                  return Container(
                    color: isMaintenance
                        ? const Color(0xFFFEF2F2)
                        : (index.isEven ? Colors.white : const Color(0xFFFAFCFF)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(
                            s.plateNumber,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: isMaintenance
                                  ? Colors.grey.shade500
                                  : const Color(0xFF0F172A),
                              decoration:
                                  isMaintenance ? TextDecoration.lineThrough : null,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 18,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: ModelBadge(modelType: s.modelType),
                          ),
                        ),
                        Expanded(
                          flex: 18,
                          child: BatteryBarsIndicator(
                            bars: s.batteryBars,
                            isRestrictedModel: s.modelType.isSwapRestricted,
                            lowThreshold: config.restrictedLowBatteryThreshold,
                            onChanged: (bars) => state.updateScooterBattery(s.id, bars),
                          ),
                        ),
                        Expanded(
                          flex: 24,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 16),
                            child: MileageProgressBar(
                              currentKm: s.monthlyMileageKm,
                              quotaKm: config.monthlyQuotaKm,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: Text(
                            '${s.totalOdometerKm.toStringAsFixed(0)} km',
                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: Row(
                            children: [
                              Transform.scale(
                                scale: 0.82,
                                child: Switch(
                                  value: !isMaintenance,
                                  onChanged: (_) => state.toggleScooterStatus(s.id),
                                ),
                              ),
                              Text(
                                isMaintenance ? '維修' : '可用',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: isMaintenance
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF15803D),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              tooltip: '編輯機車',
                              onPressed: () => _openScooterEditor(context, state, s),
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

  Widget _buildMobileFleetCards(
    BuildContext context,
    AppState state,
    List<Scooter> list,
    dynamic config,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 84),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final s = list[index];
        final isMaintenance = s.status == ScooterStatus.maintenance;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            s.plateNumber,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              decoration:
                                  isMaintenance ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          ModelBadge(modelType: s.modelType),
                          if (isMaintenance)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                '維修停用',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFB91C1C),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Switch(
                      value: !isMaintenance,
                      onChanged: (_) => state.toggleScooterStatus(s.id),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      tooltip: '編輯機車',
                      onPressed: () => _openScooterEditor(context, state, s),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    BatteryBarsIndicator(
                      bars: s.batteryBars,
                      isRestrictedModel: s.modelType.isSwapRestricted,
                      lowThreshold: state.ruleConfig.restrictedLowBatteryThreshold,
                      onChanged: (bars) => state.updateScooterBattery(s.id, bars),
                    ),
                    Text(
                      '總表 ${s.totalOdometerKm.toStringAsFixed(0)} km',
                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                MileageProgressBar(
                  currentKm: s.monthlyMileageKm,
                  quotaKm: state.ruleConfig.monthlyQuotaKm,
                ),
              ],
            ),
          ),
        );
      },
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
                    const Text('剩餘電量（滿電 5 格）：', style: TextStyle(fontSize: 12.5)),
                    const SizedBox(height: 6),
                    BatteryBarsIndicator(
                      bars: battery,
                      isRestrictedModel: modelType.isSwapRestricted,
                      onChanged: (b) => setModalState(() => battery = b),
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

const TextStyle _vehThStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: Color(0xFF475569),
);
