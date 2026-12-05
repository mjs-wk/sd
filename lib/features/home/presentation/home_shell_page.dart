import 'package:flutter/material.dart';

import '../../../core/services/app_state.dart';
import '../../dispatch/presentation/dispatch_page.dart';
import '../../history/presentation/history_page.dart';
import '../../officers/presentation/officers_page.dart';
import '../../roster/presentation/roster_page.dart';
import '../../vehicles/presentation/vehicles_page.dart';
import 'cloud_sync_dialog.dart';

class HomeShellPage extends StatefulWidget {
  const HomeShellPage({super.key});

  @override
  State<HomeShellPage> createState() => _HomeShellPageState();
}

class _HomeShellPageState extends State<HomeShellPage> {
  int _currentIndex = 0;

  static const List<String> _titles = [
    '每日配車調度',
    '多週區域排班',
    '機車車隊管理',
    '開單人員管理',
    '歷史紀錄查詢',
  ];

  static const List<({String label, IconData icon, IconData selectedIcon})> _navItems = [
    (
      label: '每日配車調度',
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment,
    ),
    (
      label: '多週區域排班',
      icon: Icons.calendar_view_week_outlined,
      selectedIcon: Icons.calendar_view_week,
    ),
    (
      label: '機車車隊管理',
      icon: Icons.two_wheeler_outlined,
      selectedIcon: Icons.two_wheeler,
    ),
    (
      label: '開單人員管理',
      icon: Icons.badge_outlined,
      selectedIcon: Icons.badge,
    ),
    (
      label: '歷史紀錄查詢',
      icon: Icons.history_outlined,
      selectedIcon: Icons.history,
    ),
  ];

  static const List<Widget> _pages = [
    DispatchPage(),
    RosterPage(),
    VehiclesPage(),
    OfficersPage(),
    HistoryPage(),
  ];

  void _openCloudDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => const CloudSyncDialog(),
    );
  }

  Future<void> _quickPush(
    BuildContext context,
    AppState state, {
    bool force = false,
  }) async {
    final res = await state.pushToGoogleSheets(force: force);
    if (!context.mounted) return;
    if (res.conflict) {
      final action = await showCloudConflictDialog(context, state, res);
      if (!context.mounted) return;
      if (action == 'pull') {
        await _quickPull(context, state);
      } else if (action == 'force') {
        await _quickPush(context, state, force: true);
      }
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }

  Future<void> _quickPull(BuildContext context, AppState state) async {
    final res = await state.pullFromGoogleSheets();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final warningCount = state.warningAssignmentCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 960;

        if (!isDesktop) {
          return _buildMobileScaffold(context, state, warningCount);
        }
        return _buildDesktopScaffold(context, state, warningCount);
      },
    );
  }

  Widget _buildMobileScaffold(
    BuildContext context,
    AppState state,
    int warningCount,
  ) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _titles[_currentIndex],
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
            Text(
              '據點：${state.ruleConfig.companyAddress} · 第 ${state.ruleConfig.currentWorkingDayOfMonth}/${state.ruleConfig.workingDaysPerMonth} 工作日',
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Google 試算表雲端同步',
            onPressed: () => _openCloudDialog(context),
            icon: Icon(
              state.isCloudConfigured ? Icons.cloud_done_outlined : Icons.cloud_outlined,
              color: state.isCloudConfigured ? const Color(0xFF15803D) : Colors.grey.shade700,
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (int index) {
          setState(() => _currentIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: warningCount > 0,
              label: Text('$warningCount'),
              child: const Icon(Icons.assignment_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: warningCount > 0,
              label: Text('$warningCount'),
              child: const Icon(Icons.assignment),
            ),
            label: '每日分配',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_view_week_outlined),
            selectedIcon: Icon(Icons.calendar_view_week),
            label: '區域排班',
          ),
          const NavigationDestination(
            icon: Icon(Icons.two_wheeler_outlined),
            selectedIcon: Icon(Icons.two_wheeler),
            label: '機車管理',
          ),
          const NavigationDestination(
            icon: Icon(Icons.badge_outlined),
            selectedIcon: Icon(Icons.badge),
            label: '人員管理',
          ),
          const NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: '歷史查詢',
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopScaffold(
    BuildContext context,
    AppState state,
    int warningCount,
  ) {
    return Scaffold(
      body: Row(
        children: [
          // Left Dark-Slate Sidebar Navigation
          Container(
            width: 236,
            color: const Color(0xFF0F172A),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Brand Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 16, 16),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.two_wheeler,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '機車調度管理',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              '電腦排班控制台 · v2.1',
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Color(0xFF1E293B), height: 1),
                const SizedBox(height: 10),
                // Navigation items
                for (var i = 0; i < _navItems.length; i++)
                  _SidebarNavItem(
                    label: _navItems[i].label,
                    icon: _currentIndex == i
                        ? _navItems[i].selectedIcon
                        : _navItems[i].icon,
                    selected: _currentIndex == i,
                    badgeCount: i == 0 ? warningCount : 0,
                    onTap: () => setState(() => _currentIndex = i),
                  ),
                const Spacer(),
                // Cloud Sync Status Box in Sidebar
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF334155)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: state.isCloudConfigured
                                    ? const Color(0xFF22C55E)
                                    : const Color(0xFFF59E0B),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                state.isCloudConfigured
                                    ? 'Google 試算表已連線'
                                    : '目前為本機存檔模式',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state.isCloudConfigured
                              ? (state.cloudVersion > 0
                                  ? '雲端版本 v${state.cloudVersion} · 防覆蓋保護中'
                                  : '支援多人排隊鎖與版本防覆蓋')
                              : '可串接 Google 試算表跨機同步',
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () => _openCloudDialog(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFF475569)),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.cloud_sync_outlined, size: 15),
                            label: const Text(
                              '試算表同步設定',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Right Main Workspace
          Expanded(
            child: Column(
              children: [
                // Top Desktop Header Bar
                Container(
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Row(
                    children: [
                      Text(
                        _titles[_currentIndex],
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '據點：${state.ruleConfig.companyAddress} · 第 ${state.ruleConfig.currentWorkingDayOfMonth}/${state.ruleConfig.workingDaysPerMonth} 工作日 · GO 新車型 10:00–16:00 換電',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (state.isSyncing) ...[
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                      ],
                      if (state.isCloudConfigured) ...[
                        OutlinedButton.icon(
                          onPressed:
                              state.isSyncing ? null : () => _quickPull(context, state),
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.cloud_download_outlined, size: 16),
                          label: const Text('從試算表載入'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed:
                              state.isSyncing ? null : () => _quickPush(context, state),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                          label: const Text('儲存至試算表'),
                        ),
                        const SizedBox(width: 8),
                      ],
                      IconButton(
                        tooltip: 'Google 試算表雲端設定',
                        onPressed: () => _openCloudDialog(context),
                        icon: Icon(
                          state.isCloudConfigured
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_outlined,
                          color: state.isCloudConfigured
                              ? const Color(0xFF15803D)
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
                // Main Page Content
                Expanded(
                  child: IndexedStack(
                    index: _currentIndex,
                    children: _pages,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Material(
        color: selected ? const Color(0xFF1D4ED8) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: selected ? Colors.white : const Color(0xFF94A3B8),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? Colors.white : const Color(0xFFCBD5E1),
                    ),
                  ),
                ),
                if (badgeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
