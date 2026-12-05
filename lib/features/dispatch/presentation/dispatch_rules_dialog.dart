import 'package:flutter/material.dart';

import '../../../core/models/dispatch_models.dart';

class DispatchRulesDialog extends StatefulWidget {
  const DispatchRulesDialog({
    super.key,
    required this.initialConfig,
  });

  final DispatchRuleConfig initialConfig;

  @override
  State<DispatchRulesDialog> createState() => _DispatchRulesDialogState();
}

class _DispatchRulesDialogState extends State<DispatchRulesDialog> {
  late int _lowBatteryThreshold;
  late double _maxDistKm;
  late double _monthlyQuotaKm;
  late int _currentDay;

  @override
  void initState() {
    super.initState();
    _lowBatteryThreshold = widget.initialConfig.restrictedLowBatteryThreshold;
    _maxDistKm = widget.initialConfig.restrictedLowBatteryMaxDistanceKm;
    _monthlyQuotaKm = widget.initialConfig.monthlyQuotaKm;
    _currentDay = widget.initialConfig.currentWorkingDayOfMonth;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('自動配車規則設定'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: const Text(
                  '車型說明：GO 新車型（18 輛）僅限 10:00–16:00 外部換電（08:30–10:00 無法換電）；EZ1（13）／宏（10）全時段外部換電；中華（13）為舊車型，公司內充電無需外部換電亦無需統計電量。',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFF9A3412)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'GO 車型低電觸發門檻：≤ $_lowBatteryThreshold 格（滿電 5 格）',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Slider(
                value: _lowBatteryThreshold.toDouble(),
                min: 1,
                max: 4,
                divisions: 3,
                label: '≤ $_lowBatteryThreshold 格',
                onChanged: (v) => setState(() => _lowBatteryThreshold = v.round()),
              ),
              const SizedBox(height: 8),
              Text(
                '低電 GO 車最遠可派距離：≤ ${_maxDistKm.toStringAsFixed(1)} km（最遠 8.5 km）',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Slider(
                value: _maxDistKm,
                min: 1.0,
                max: 8.5,
                divisions: 15,
                label: '${_maxDistKm.toStringAsFixed(1)} km',
                onChanged: (v) => setState(
                  () => _maxDistKm = double.parse(v.toStringAsFixed(1)),
                ),
              ),
              const Divider(height: 24),
              Text(
                '全車隊月里程配額：${_monthlyQuotaKm.toStringAsFixed(0)} km / 月',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Slider(
                value: _monthlyQuotaKm,
                min: 1000,
                max: 2400,
                divisions: 14,
                label: '${_monthlyQuotaKm.toStringAsFixed(0)} km',
                onChanged: (v) => setState(() => _monthlyQuotaKm = v.roundToDouble()),
              ),
              const SizedBox(height: 8),
              Text(
                '目前本月進度：第 $_currentDay / ${widget.initialConfig.workingDaysPerMonth} 天（週一～週日 7 天班）',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Slider(
                value: _currentDay.toDouble(),
                min: 1,
                max: widget.initialConfig.workingDaysPerMonth.toDouble(),
                divisions: widget.initialConfig.workingDaysPerMonth - 1,
                label: '第 $_currentDay 天',
                onChanged: (v) => setState(() => _currentDay = v.round()),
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
            Navigator.of(context).pop(
              widget.initialConfig.copyWith(
                restrictedLowBatteryThreshold: _lowBatteryThreshold,
                restrictedLowBatteryMaxDistanceKm: _maxDistKm,
                monthlyQuotaKm: _monthlyQuotaKm,
                currentWorkingDayOfMonth: _currentDay,
              ),
            );
          },
          child: const Text('套用並重新配車'),
        ),
      ],
    );
  }
}
