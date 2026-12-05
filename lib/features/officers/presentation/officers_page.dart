import 'package:flutter/material.dart';

import '../../../core/models/officer.dart';
import '../../../core/services/app_state.dart';

class OfficersPage extends StatefulWidget {
  const OfficersPage({super.key});

  @override
  State<OfficersPage> createState() => _OfficersPageState();
}

class _OfficersPageState extends State<OfficersPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final q = _search.trim().toLowerCase();

    final list = state.officers.where((o) {
      if (q.isEmpty) return true;
      return o.name.toLowerCase().contains(q) ||
          o.employeeNo.toLowerCase().contains(q);
    }).toList();

    final activeCount = state.officers.where((o) => o.isActive).length;
    final ownCount = state.officers.where((o) => o.usesOwnScooter).length;
    final highCount = state.officers.where((o) => o.mileageFactor >= 1.10).length;
    final lowCount = state.officers.where((o) => o.mileageFactor <= 0.92).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 900;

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
              Container(
                color: Colors.white,
                padding: EdgeInsets.fromLTRB(
                  isDesktop ? 20 : 14,
                  10,
                  isDesktop ? 20 : 14,
                  12,
                ),
                child: isDesktop
                    ? Row(
                        children: [
                          SizedBox(
                            width: 280,
                            child: TextField(
                              decoration: const InputDecoration(
                                hintText: '搜尋人員姓名或工號...',
                                prefixIcon: Icon(Icons.search, size: 18),
                              ),
                              onChanged: (v) => setState(() => _search = v),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            '共 ${state.officers.length} 人（在勤 $activeCount 人 · 自備電動車 $ownCount 人）· 省里程型 $lowCount 人 / 高里程型 $highCount 人',
                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: () => _openOfficerEditor(context, state, null),
                            icon: const Icon(Icons.person_add_outlined, size: 17),
                            label: const Text('新增人員'),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '共 ${state.officers.length} 人（在勤 $activeCount 人 · 自備電動車 $ownCount 人）· 省里程型 $lowCount 人 / 高里程型 $highCount 人',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            decoration: const InputDecoration(
                              hintText: '搜尋人員姓名或工號...',
                              prefixIcon: Icon(Icons.search, size: 18),
                            ),
                            onChanged: (v) => setState(() => _search = v),
                          ),
                        ],
                      ),
              ),
              const Divider(height: 1),
              Expanded(
                child: isDesktop
                    ? _buildDesktopOfficerTable(context, state, list)
                    : _buildMobileOfficerCards(context, state, list),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDesktopOfficerTable(
    BuildContext context,
    AppState state,
    List<Officer> list,
  ) {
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
                  SizedBox(width: 90, child: Text('工號', style: _offThStyle)),
                  SizedBox(width: 140, child: Text('姓名 / 配車方式', style: _offThStyle)),
                  Expanded(flex: 16, child: Text('騎行習慣 / 里程係數', style: _offThStyle)),
                  Expanded(flex: 24, child: Text('預設常駐區域', style: _offThStyle)),
                  Expanded(flex: 14, child: Text('常駐預估日里程', style: _offThStyle)),
                  SizedBox(width: 100, child: Text('出勤狀態', style: _offThStyle)),
                  SizedBox(
                    width: 60,
                    child: Text('編輯', style: _offThStyle, textAlign: TextAlign.right),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: list.length,
                separatorBuilder: (_, _) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final o = list[index];
                  final defaultArea = state.areaById(o.defaultAreaId);
                  final estKm = defaultArea == null ? null : o.estimateDailyKm(defaultArea);

                  final (Color badgeBg, Color badgeFg) = o.mileageFactor >= 1.10
                      ? (const Color(0xFFFFF3E0), const Color(0xFFC2410C))
                      : o.mileageFactor <= 0.92
                          ? (const Color(0xFFDCFCE7), const Color(0xFF15803D))
                          : (const Color(0xFFE8F1FD), const Color(0xFF1D4ED8));

                  return Container(
                    color: !o.isActive
                        ? const Color(0xFFFEF2F2)
                        : (index.isEven ? Colors.white : const Color(0xFFFAFCFF)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: Text(
                            o.employeeNo,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1A56DB),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 140,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              if (o.usesOwnScooter)
                                Container(
                                  margin: const EdgeInsets.only(top: 2),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    '自備電動車',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 16,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${o.habitLabel} ${o.mileageFactor.toStringAsFixed(2)}x',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: badgeFg,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 24,
                          child: Text(
                            defaultArea == null
                                ? '未設常駐區域'
                                : '[${defaultArea.code}] ${defaultArea.name} (${defaultArea.distanceFromCompanyKm.toStringAsFixed(1)}km)',
                            style: TextStyle(fontSize: 12.5, color: Colors.grey.shade800),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Expanded(
                          flex: 14,
                          child: Text(
                            estKm == null ? '-' : '${estKm.toStringAsFixed(1)} km / 日',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SizedBox(
                          width: 100,
                          child: Row(
                            children: [
                              Transform.scale(
                                scale: 0.82,
                                child: Switch(
                                  value: o.isActive,
                                  onChanged: (_) => state.toggleOfficerActive(o.id),
                                ),
                              ),
                              Text(
                                o.isActive ? '在勤' : '停班',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: o.isActive
                                      ? const Color(0xFF15803D)
                                      : const Color(0xFFDC2626),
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
                              tooltip: '編輯人員',
                              onPressed: () => _openOfficerEditor(context, state, o),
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

  Widget _buildMobileOfficerCards(
    BuildContext context,
    AppState state,
    List<Officer> list,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 84),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final o = list[index];
        final defaultArea = state.areaById(o.defaultAreaId);
        final estKm = defaultArea == null ? null : o.estimateDailyKm(defaultArea);

        final (Color badgeBg, Color badgeFg) = o.mileageFactor >= 1.10
            ? (const Color(0xFFFFF3E0), const Color(0xFFC2410C))
            : o.mileageFactor <= 0.92
                ? (const Color(0xFFDCFCE7), const Color(0xFF15803D))
                : (const Color(0xFFE8F1FD), const Color(0xFF1D4ED8));

        return Card(
          child: ListTile(
            title: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${o.name} (${o.employeeNo})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                if (o.usesOwnScooter)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '自備電動車',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${o.habitLabel} ${o.mileageFactor.toStringAsFixed(2)}x',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: badgeFg,
                    ),
                  ),
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                defaultArea == null
                    ? '未設常駐區域'
                    : '常駐：[${defaultArea.code}] ${defaultArea.name} · 預計日里程 ${estKm!.toStringAsFixed(1)} km',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: o.isActive,
                  onChanged: (_) => state.toggleOfficerActive(o.id),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  tooltip: '編輯人員',
                  onPressed: () => _openOfficerEditor(context, state, o),
                ),
              ],
            ),
          ),
        );
      },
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

    final result = await showDialog<Officer>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: Text(existing == null ? '新增開單員' : '編輯 ${existing.name}'),
              content: SizedBox(
                width: 390,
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
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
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
                      initialValue: defaultAreaId,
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
                        '騎自備電動車（不佔用公司機車）',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        '開啟後仍會參與區域排班，但不列入每日公司車自動配對',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      value: usesOwnScooter,
                      onChanged: (v) => setModalState(() => usesOwnScooter = v),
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
                        isActive: existing?.isActive ?? true,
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

const TextStyle _offThStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w700,
  color: Color(0xFF475569),
);
