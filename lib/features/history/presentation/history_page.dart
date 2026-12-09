import 'package:flutter/material.dart';

import '../../../core/models/history_models.dart';
import '../../../core/services/app_state.dart';
import '../../../core/widgets/status_widgets.dart';

enum _HistoryViewMode { dailyLog, scooterMonthly, officerMonthly }

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  _HistoryViewMode _mode = _HistoryViewMode.dailyLog;
  String? _selectedMonth; // null = 全部月份
  String? _selectedDate; // null = 全部日期
  String _search = '';

  String _monthLabel(String ym) {
    final now = DateTime.now();
    final curYm = WeekDateUtils.toYearMonth(now);
    final prev1 = WeekDateUtils.toYearMonth(DateTime(now.year, now.month - 1, 1));
    final prev2 = WeekDateUtils.toYearMonth(DateTime(now.year, now.month - 2, 1));
    if (ym == curYm) return '$ym (本月)';
    if (ym == prev1) return '$ym (上個月)';
    if (ym == prev2) return '$ym (上上個月)';
    return ym;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final months = state.availableHistoryMonths;
    final dates = state.availableHistoryDates(yearMonth: _selectedMonth);
    if (_selectedDate != null && !dates.contains(_selectedDate)) {
      _selectedDate = null;
    }

    final q = _search.trim().toLowerCase();
    final filtered = state.historyRecords.where((r) {
      if (_selectedMonth != null && r.yearMonth != _selectedMonth) return false;
      if (_mode == _HistoryViewMode.dailyLog &&
          _selectedDate != null &&
          r.dateIso != _selectedDate) {
        return false;
      }
      if (q.isNotEmpty) {
        return r.officerName.toLowerCase().contains(q) ||
            r.officerNo.toLowerCase().contains(q) ||
            r.plateNumber.toLowerCase().contains(q) ||
            r.areaName.toLowerCase().contains(q) ||
            r.areaCode.toLowerCase().contains(q) ||
            r.dateIso.contains(q);
      }
      return true;
    }).toList()
      ..sort((a, b) {
        final c = b.dateIso.compareTo(a.dateIso);
        return c != 0 ? c : a.officerNo.compareTo(b.officerNo);
      });

    final uniqueDates = filtered.map((r) => r.dateIso).toSet().length;
    final totalKm = filtered.fold<double>(0, (s, r) => s + r.actualKm);
    final avgKm = filtered.isEmpty ? 0.0 : totalKm / filtered.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

        return Column(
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sub-view mode switcher
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SelectablePill(
                        label: '每日配車與收班明細',
                        icon: Icons.receipt_long_outlined,
                        selected: _mode == _HistoryViewMode.dailyLog,
                        onTap: () => setState(() => _mode = _HistoryViewMode.dailyLog),
                      ),
                      SelectablePill(
                        label: '月度車輛里程報表',
                        icon: Icons.two_wheeler_outlined,
                        selected: _mode == _HistoryViewMode.scooterMonthly,
                        onTap: () =>
                            setState(() => _mode = _HistoryViewMode.scooterMonthly),
                      ),
                      SelectablePill(
                        label: '月度人員出勤統計',
                        icon: Icons.people_outline,
                        selected: _mode == _HistoryViewMode.officerMonthly,
                        onTap: () =>
                            setState(() => _mode = _HistoryViewMode.officerMonthly),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Month selector pills (本月 / 上個月 / 上上個月 / 全部)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        '查詢月份：',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      SelectablePill(
                        label: '全部月份',
                        selected: _selectedMonth == null,
                        onTap: () => setState(() {
                          _selectedMonth = null;
                          _selectedDate = null;
                        }),
                      ),
                      for (final ym in months)
                        SelectablePill(
                          label: _monthLabel(ym),
                          selected: _selectedMonth == ym,
                          onTap: () => setState(() {
                            _selectedMonth = ym;
                            _selectedDate = null;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Search + specific date dropdown + summary
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: isDesktop ? 280 : double.infinity,
                        child: TextField(
                          decoration: const InputDecoration(
                            hintText: '搜尋姓名、車牌 (如 EMA-1030)、路段或日期...',
                            prefixIcon: Icon(Icons.search, size: 18),
                          ),
                          onChanged: (v) => setState(() => _search = v),
                        ),
                      ),
                      if (_mode == _HistoryViewMode.dailyLog && dates.isNotEmpty)
                        DropdownButton<String?>(
                          value: _selectedDate,
                          underline: const SizedBox.shrink(),
                          items: [
                            DropdownMenuItem<String?>(
                              value: null,
                              child: Text('日期：全部 (${dates.length} 天)'),
                            ),
                            ...dates.map(
                              (d) => DropdownMenuItem<String?>(
                                value: d,
                                child: Text(d),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _selectedDate = v),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Text(
                          '符合 ${filtered.length} 筆（$uniqueDates 天）· 累計實跑 ${totalKm.toStringAsFixed(1)} km · 均 ${avgKm.toStringAsFixed(1)} km/趟',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(child: Text('查無符合條件的歷史紀錄'))
                  : switch (_mode) {
                      _HistoryViewMode.dailyLog =>
                        _buildDailyLogView(filtered, isDesktop),
                      _HistoryViewMode.scooterMonthly =>
                        _buildScooterSummaryView(filtered, state.ruleConfig.monthlyQuotaKm, isDesktop),
                      _HistoryViewMode.officerMonthly =>
                        _buildOfficerSummaryView(filtered, isDesktop),
                    },
            ),
          ],
        );
      },
    );
  }

  Widget _buildDailyLogView(List<HistoryRecord> rows, bool isDesktop) {
    if (!isDesktop) {
      return ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final r = rows[index];
          return Card(
            child: ListTile(
              title: Text(
                '${r.dateIso} (${r.weekdayLabel}) · ${r.officerName} (${r.officerNo})',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '[${r.areaCode}] ${r.areaName} (${r.distanceKm.toStringAsFixed(1)}km)\n'
                  '車輛：${r.plateNumber}（${r.modelLabel}）· 實跑 ${r.actualKm.toStringAsFixed(1)} km'
                  '${(r.isOwnScooter || r.endBatteryBars <= 0) ? '' : ' · 收班 ${r.endBatteryBars}/5格'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          );
        },
      );
    }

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
              child: const Row(
                children: [
                  SizedBox(width: 128, child: Text('日期 / 星期', style: _histThStyle)),
                  Expanded(flex: 14, child: Text('開單員', style: _histThStyle)),
                  Expanded(flex: 22, child: Text('負責路段（距公司）', style: _histThStyle)),
                  Expanded(flex: 16, child: Text('使用車輛 / 車型', style: _histThStyle)),
                  SizedBox(width: 90, child: Text('預估里程', style: _histThStyle)),
                  SizedBox(width: 96, child: Text('實際里程', style: _histThStyle)),
                  SizedBox(width: 96, child: Text('收班電量', style: _histThStyle)),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: rows.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final r = rows[index];
                  return Container(
                    color: index.isEven ? Colors.white : const Color(0xFFFAFCFF),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 128,
                          child: Text(
                            '${r.dateIso} ${r.weekdayLabel}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(
                            '${r.officerName} (${r.officerNo})',
                            style: const TextStyle(fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          flex: 22,
                          child: Text(
                            '[${r.areaCode}] ${r.areaName} (${r.distanceKm.toStringAsFixed(1)}km)',
                            style: const TextStyle(fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          flex: 16,
                          child: Text(
                            r.isOwnScooter
                                ? '自備電動車'
                                : '${r.plateNumber} · ${r.modelLabel}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: r.isOwnScooter
                                  ? const Color(0xFFB45309)
                                  : const Color(0xFF1A56DB),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 90,
                          child: Text(
                            '${r.estimatedDailyKm.toStringAsFixed(1)} km',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: Text(
                            '${r.actualKm.toStringAsFixed(1)} km',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: Text(
                            r.isOwnScooter
                                ? '—'
                                : r.endBatteryBars <= 0
                                    ? '公司充電'
                                    : '${r.endBatteryBars} / 5 格',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: r.isOwnScooter
                                  ? Colors.grey
                                  : r.endBatteryBars <= 0
                                      ? const Color(0xFF0F766E)
                                      : r.endBatteryBars <= 2
                                          ? const Color(0xFFDC2626)
                                          : const Color(0xFF15803D),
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

  Widget _buildScooterSummaryView(
    List<HistoryRecord> rows,
    double monthlyQuotaKm,
    bool isDesktop,
  ) {
    final grouped = <String, ({String plate, String model, int days, double km})>{};
    for (final r in rows) {
      if (r.isOwnScooter) continue;
      final prev = grouped[r.plateNumber];
      grouped[r.plateNumber] = (
        plate: r.plateNumber,
        model: r.modelLabel,
        days: (prev?.days ?? 0) + 1,
        km: (prev?.km ?? 0) + r.actualKm,
      );
    }
    final summary = grouped.values.toList()..sort((a, b) => b.km.compareTo(a.km));

    return Padding(
      padding: EdgeInsets.fromLTRB(isDesktop ? 20 : 12, 12, isDesktop ? 20 : 12, 16),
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
              child: const Row(
                children: [
                  SizedBox(width: 110, child: Text('車牌號碼', style: _histThStyle)),
                  Expanded(flex: 14, child: Text('車型', style: _histThStyle)),
                  SizedBox(width: 86, child: Text('紀錄天數', style: _histThStyle)),
                  SizedBox(width: 110, child: Text('區間實跑總計', style: _histThStyle)),
                  SizedBox(width: 100, child: Text('平均日里程', style: _histThStyle)),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: summary.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final item = summary[index];
                  final avg = item.days == 0 ? 0.0 : item.km / item.days;
                  return Container(
                    color: index.isEven ? Colors.white : const Color(0xFFFAFCFF),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text(
                            item.plate,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1A56DB),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(item.model, style: const TextStyle(fontSize: 12.5)),
                        ),
                        SizedBox(
                          width: 86,
                          child: Text('${item.days} 天'),
                        ),
                        SizedBox(
                          width: 110,
                          child: Text(
                            '${item.km.toStringAsFixed(1)} km',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: item.km > monthlyQuotaKm
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 100,
                          child: Text('${avg.toStringAsFixed(1)} km/日'),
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

  Widget _buildOfficerSummaryView(List<HistoryRecord> rows, bool isDesktop) {
    final grouped = <String,
        ({String no, String name, bool own, int days, double km})>{};
    for (final r in rows) {
      final prev = grouped[r.officerNo];
      grouped[r.officerNo] = (
        no: r.officerNo,
        name: r.officerName,
        own: r.isOwnScooter,
        days: (prev?.days ?? 0) + 1,
        km: (prev?.km ?? 0) + r.actualKm,
      );
    }
    final summary = grouped.values.toList()..sort((a, b) => b.km.compareTo(a.km));

    return Padding(
      padding: EdgeInsets.fromLTRB(isDesktop ? 20 : 12, 12, isDesktop ? 20 : 12, 16),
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
              child: const Row(
                children: [
                  SizedBox(width: 84, child: Text('工號', style: _histThStyle)),
                  Expanded(flex: 14, child: Text('姓名 / 配車方式', style: _histThStyle)),
                  SizedBox(width: 86, child: Text('出勤天數', style: _histThStyle)),
                  SizedBox(width: 110, child: Text('區間總里程', style: _histThStyle)),
                  SizedBox(width: 100, child: Text('平均日里程', style: _histThStyle)),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: summary.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final item = summary[index];
                  final avg = item.days == 0 ? 0.0 : item.km / item.days;
                  return Container(
                    color: index.isEven ? Colors.white : const Color(0xFFFAFCFF),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 84,
                          child: Text(
                            item.no,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A56DB),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(
                            item.own ? '${item.name}（自備電動車）' : item.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SizedBox(
                          width: 86,
                          child: Text('${item.days} 天'),
                        ),
                        SizedBox(
                          width: 110,
                          child: Text(
                            '${item.km.toStringAsFixed(1)} km',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        SizedBox(
                          width: 100,
                          child: Text('${avg.toStringAsFixed(1)} km/日'),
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
}

const TextStyle _histThStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: Color(0xFF475569),
);
