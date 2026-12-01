import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import 'analytics_screen.dart';
import 'dashboard_screen.dart';
import 'inputs_screen.dart';
import 'photo_logs_screen.dart';
import 'plants_screen.dart';
import 'settings_sync_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const _screens = [
    DashboardScreen(),
    PlantsScreen(),
    InputsScreen(),
    AnalyticsScreen(),
    PhotoLogsScreen(),
    SettingsSyncScreen(),
  ];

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('AgroLog 农艺与园艺记录'),
        actions: [
          if (provider.pendingImageTasks > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Chip(
                avatar: const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                label: Text('处理图片 (${provider.pendingImageTasks})'),
              ),
            ),
          IconButton(
            tooltip: '立即同步 (WebDAV)',
            onPressed: provider.isSyncing ? null : () => provider.syncNow(),
            icon: provider.isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (i) =>
                      setState(() => _selectedIndex = i),
                  labelType: NavigationRailLabelType.all,
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard),
                      label: Text('今日概览'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.eco_outlined),
                      selectedIcon: Icon(Icons.eco),
                      label: Text('植物管理'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.science_outlined),
                      selectedIcon: Icon(Icons.science),
                      label: Text('肥药库'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.bar_chart_outlined),
                      selectedIcon: Icon(Icons.bar_chart),
                      label: Text('施肥统计'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.photo_library_outlined),
                      selectedIcon: Icon(Icons.photo_library),
                      label: Text('图像日志'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.sync_outlined),
                      selectedIcon: Icon(Icons.sync),
                      label: Text('同步设置'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: _screens[_selectedIndex]),
              ],
            )
          : _screens[_selectedIndex],
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.dashboard_outlined), label: '概览'),
                NavigationDestination(
                    icon: Icon(Icons.eco_outlined), label: '植物'),
                NavigationDestination(
                    icon: Icon(Icons.science_outlined), label: '肥药'),
                NavigationDestination(
                    icon: Icon(Icons.bar_chart_outlined), label: '统计'),
                NavigationDestination(
                    icon: Icon(Icons.photo_library_outlined), label: '图志'),
                NavigationDestination(
                    icon: Icon(Icons.settings_outlined), label: '同步'),
              ],
            ),
    );
  }
}
