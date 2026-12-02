import 'package:flutter/material.dart';
import 'inputs_screen.dart';
import 'plants_screen.dart';

/// Unified Management Screen combining Plants and Fertilizers/PGRs/Pesticides.
class ManagementScreen extends StatefulWidget {
  const ManagementScreen({super.key});

  @override
  State<ManagementScreen> createState() => _ManagementScreenState();
}

class _ManagementScreenState extends State<ManagementScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(44),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: _tabCtrl,
                  isScrollable: true,
                  tabs: const [
                    Tab(text: '植物管理'),
                    Tab(text: '大量元素肥'),
                    Tab(text: '中微量元素'),
                    Tab(text: '生长调节剂'),
                    Tab(text: '农药管理'),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => InputsScreen.showDilutionCalculator(context),
                icon: const Icon(Icons.calculate_outlined, size: 17),
                label: const Text('配比计算'),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: const [
          PlantsScreen(),
          InputsScreen(initialTab: 0, showAppBar: false),
          InputsScreen(initialTab: 1, showAppBar: false),
          InputsScreen(initialTab: 2, showAppBar: false),
          InputsScreen(initialTab: 3, showAppBar: false),
        ],
      ),
    );
  }
}
