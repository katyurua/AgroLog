import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import 'inputs_screen.dart';
import 'plants_screen.dart';

/// 移动端友好的管理中心首页：采用大触控面积卡片宫格 + 独立子页面导航，替代浏览器式顶部标签页。
class ManagementScreen extends StatelessWidget {
  const ManagementScreen({super.key});

  void _openSubPage(BuildContext context, String title, Widget body) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: body,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final colorScheme = Theme.of(context).colorScheme;

    final items = <_ManageTileData>[
      _ManageTileData(
        title: '植物管理',
        subtitle: '${provider.plants.length} 种作物',
        icon: Icons.eco_outlined,
        color: colorScheme.primary,
        onTap: () => _openSubPage(context, '植物管理', const PlantsScreen()),
      ),
      _ManageTileData(
        title: '大量元素肥',
        subtitle: '${provider.macroFertilizers.length} 款产品',
        icon: Icons.science_outlined,
        color: Colors.green.shade700,
        onTap: () => _openSubPage(
          context,
          '大量元素肥',
          const InputsScreen(initialTab: 0, showAppBar: false),
        ),
      ),
      _ManageTileData(
        title: '中微量元素',
        subtitle: '${provider.microFertilizers.length} 款产品',
        icon: Icons.grain_outlined,
        color: Colors.teal.shade700,
        onTap: () => _openSubPage(
          context,
          '中微量元素',
          const InputsScreen(initialTab: 1, showAppBar: false),
        ),
      ),
      _ManageTileData(
        title: '生长调节剂',
        subtitle: '${provider.growthRegulators.length} 款产品',
        icon: Icons.trending_up_outlined,
        color: Colors.indigo.shade600,
        onTap: () => _openSubPage(
          context,
          '生长调节剂',
          const InputsScreen(initialTab: 2, showAppBar: false),
        ),
      ),
      _ManageTileData(
        title: '农药管理',
        subtitle: '${provider.pesticides.length} 款药剂',
        icon: Icons.shield_outlined,
        color: Colors.deepOrange.shade700,
        onTap: () => _openSubPage(
          context,
          '农药管理',
          const InputsScreen(initialTab: 3, showAppBar: false),
        ),
      ),
      _ManageTileData(
        title: '配比计算器',
        subtitle: '稀释倍率 / PPM 换算',
        icon: Icons.calculate_outlined,
        color: Colors.blueGrey.shade700,
        onTap: () => InputsScreen.showDilutionCalculator(context),
      ),
    ];

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '选择要管理的分类',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.28,
            ),
            itemBuilder: (ctx, i) {
              final item = items[i];
              return Card(
                clipBehavior: Clip.antiAlias,
                margin: EdgeInsets.zero,
                child: InkWell(
                  onTap: item.onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: item.color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(item.icon, color: item.color, size: 24),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.subtitle,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ManageTileData {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ManageTileData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}
