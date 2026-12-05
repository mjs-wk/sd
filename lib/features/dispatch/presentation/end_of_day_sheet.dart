import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/models/dispatch_models.dart';
import '../../../core/services/app_state.dart';
import '../../../core/widgets/status_widgets.dart';

class EndOfDaySheet extends StatefulWidget {
  const EndOfDaySheet({super.key});

  @override
  State<EndOfDaySheet> createState() => _EndOfDaySheetState();
}

class _EndOfDaySheetState extends State<EndOfDaySheet> {
  final Map<String, TextEditingController> _kmControllers = {};
  final Map<String, int> _batteryByScooter = {};
  bool _advanceToNextDay = true;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final state = AppStateScope.of(context);
    for (final a in state.assignments) {
      final scooter = state.scooterById(a.scooterId);
      if (scooter == null) continue;
      _kmControllers[scooter.id] = TextEditingController(
        text: a.estimatedDailyKm.toStringAsFixed(1),
      );
      _batteryByScooter[scooter.id] = scooter.batteryBars;
    }
  }

  @override
  void dispose() {
    for (final c in _kmControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _simulateEndOfDay(AppState state) {
    final rng = math.Random();
    setState(() {
      for (final a in state.assignments) {
        final scooter = state.scooterById(a.scooterId);
        if (scooter == null) continue;
        final jitter = (rng.nextDouble() - 0.5) * 8.0;
        final actual = (a.estimatedDailyKm + jitter).clamp(12.0, 95.0);
        _kmControllers[scooter.id]?.text = actual.toStringAsFixed(1);
        _batteryByScooter[scooter.id] = 2 + rng.nextInt(4);
      }
    });
  }

  void _submit(AppState state) {
    final records = <EndOfDayRecord>[];
    for (final a in state.assignments) {
      final scooterId = a.scooterId;
      final kmText = _kmControllers[scooterId]?.text.trim() ?? '';
      final km = double.tryParse(kmText) ?? a.estimatedDailyKm;
      final bars = _batteryByScooter[scooterId] ?? 4;
      records.add(
        EndOfDayRecord(
          scooterId: scooterId,
          actualKm: km.clamp(0.0, 250.0),
          remainingBatteryBars: bars.clamp(1, 5),
        ),
      );
    }

    state.commitEndOfDayRecords(
      records,
      advanceToNextDay: _advanceToNextDay,
    );

    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final assignments = state.assignments;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 680),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '收班登錄實際里程與剩餘電量（${state.selectedDateIso} ${state.selectedDayLabel}）',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '儲存後將自動歸檔至「歷史紀錄查詢」、累加本月里程，並更新隔天排車電量',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _simulateEndOfDay(state),
                    icon: const Icon(Icons.casino_outlined, size: 18),
                    label: const Text('模擬資料'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: assignments.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final a = assignments[index];
                  final scooter = state.scooterById(a.scooterId);
                  final officer = state.officerById(a.officerId);
                  final area = state.areaById(a.areaId);
                  if (scooter == null || officer == null || area == null) {
                    return const SizedBox.shrink();
                  }

                  final bars = _batteryByScooter[scooter.id] ?? scooter.batteryBars;

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        SizedBox(
                          width: 220,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    scooter.plateNumber,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(width: 6),
                                  ModelBadge(modelType: scooter.modelType, compact: true),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${officer.name} · ${area.name}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 120,
                          child: TextField(
                            controller: _kmControllers[scooter.id],
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: '今日實際(km)',
                              isDense: true,
                            ),
                          ),
                        ),
                        if (scooter.modelType.isCompanyBattery)
                          const CompanyBatteryTag()
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '收班剩餘電量（點擊格數）',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              BatteryBarsIndicator(
                                bars: bars,
                                isRestrictedModel: scooter.modelType.isSwapRestricted,
                                lowThreshold:
                                    state.ruleConfig.restrictedLowBatteryThreshold,
                                onChanged: (nextBars) {
                                  setState(() {
                                    _batteryByScooter[scooter.id] = nextBars;
                                  });
                                },
                              ),
                            ],
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      value: _advanceToNextDay,
                      onChanged: (v) => setState(() => _advanceToNextDay = v ?? true),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        '儲存後自動切換至下一天並重排隔天配車',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () => _submit(state),
                    icon: const Icon(Icons.check),
                    label: const Text('確認提交'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
