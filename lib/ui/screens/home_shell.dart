import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import 'analytics_screen.dart';
import 'care_plans_screen.dart';
import 'dashboard_screen.dart';
import 'management_screen.dart';
import 'photo_logs_screen.dart';
import 'settings_sync_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  void _navigateToTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final isWide = MediaQuery.of(context).size.width >= 840;

    if (provider.isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('正在初始化农艺数据库...'),
            ],
          ),
        ),
      );
    }

    final screens = [
      DashboardScreen(onNavigateTab: _navigateToTab),
      const CarePlansScreen(),
      const ManagementScreen(),
      const AnalyticsScreen(),
      const PhotoLogsScreen(),
      const SettingsSyncScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 56,
        title: const Text('AgroLog 农艺与园艺记录', style: TextStyle(fontSize: 18)),
        actions: [
          if (provider.pendingImageTasks > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Chip(
                visualDensity: VisualDensity.compact,
                avatar: const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                label: Text('处理图片 (${provider.pendingImageTasks})',
                    style: const TextStyle(fontSize: 11)),
              ),
            ),
          IconButton(
            tooltip: '立即同步 (WebDAV)',
            onPressed: provider.isSyncing ? null : () => provider.syncNow(),
            icon: provider.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _navigateToTab,
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard),
                      label: Text('概览'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.event_repeat_outlined),
                      selectedIcon: Icon(Icons.event_repeat),
                      label: Text('打卡'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.inventory_2_outlined),
                      selectedIcon: Icon(Icons.inventory_2),
                      label: Text('管理'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.bar_chart_outlined),
                      selectedIcon: Icon(Icons.bar_chart),
                      label: Text('统计'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.photo_library_outlined),
                      selectedIcon: Icon(Icons.photo_library),
                      label: Text('图志'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.settings_outlined),
                      selectedIcon: Icon(Icons.settings),
                      label: Text('设置'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: screens[_selectedIndex]),
              ],
            )
          : screens[_selectedIndex],
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              height: 68,
              selectedIndex: _selectedIndex,
              onDestinationSelected: _navigateToTab,
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined),
                    selectedIcon: Icon(Icons.dashboard),
                    label: '概览'),
                NavigationDestination(
                    icon: Icon(Icons.event_repeat_outlined),
                    selectedIcon: Icon(Icons.event_repeat),
                    label: '打卡'),
                NavigationDestination(
                    icon: Icon(Icons.inventory_2_outlined),
                    selectedIcon: Icon(Icons.inventory_2),
                    label: '管理'),
                NavigationDestination(
                    icon: Icon(Icons.bar_chart_outlined),
                    selectedIcon: Icon(Icons.bar_chart),
                    label: '统计'),
                NavigationDestination(
                    icon: Icon(Icons.photo_library_outlined),
                    selectedIcon: Icon(Icons.photo_library),
                    label: '图志'),
                NavigationDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings),
                    label: '设置'),
              ],
            ),
    );
  }
}
