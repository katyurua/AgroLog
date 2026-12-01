import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import '../widgets/manual_application_dialog.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final duePlans = provider.carePlans.where((p) => p.isDueNow).toList();
    final plantMap = {for (final p in provider.plants) p.id: p};
    final dateFmt = DateFormat('yyyy-MM-dd');

    // Find plants currently in PHI safety interval
    final phiWarnings = <({String plantName, DateTime safeDate})>[];
    for (final plant in provider.plants) {
      final safeDate = provider.activeSafeHarvestDateForPlant(plant.id);
      if (safeDate != null) {
        phiWarnings.add((plantName: plant.name, safeDate: safeDate));
      }
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (provider.syncStatusMessage.isNotEmpty)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: ListTile(
              leading: const Icon(Icons.cloud_done_outlined),
              title: Text(provider.syncStatusMessage),
              subtitle: provider.lastSyncTime != null
                  ? Text(
                      '上次同步: ${DateFormat('yyyy-MM-dd HH:mm').format(provider.lastSyncTime!)}')
                  : null,
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatCard(
              icon: Icons.eco,
              label: '在管植物',
              value: '${provider.plants.length}',
            ),
            _StatCard(
              icon: Icons.check_circle_outline,
              label: '待打卡方案',
              value: '${duePlans.length}',
              highlight: duePlans.isNotEmpty,
            ),
            _StatCard(
              icon: Icons.warning_amber_rounded,
              label: '安全间隔期预警',
              value: '${phiWarnings.length}',
              highlight: phiWarnings.isNotEmpty,
            ),
            _StatCard(
              icon: Icons.photo_camera_outlined,
              label: '图像日志',
              value: '${provider.photoLogs.length}',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            FilledButton.icon(
              onPressed: provider.plants.isEmpty
                  ? null
                  : () => showDialog(
                        context: context,
                        builder: (_) => const ManualApplicationDialog(),
                      ),
              icon: const Icon(Icons.add_task),
              label: const Text('手动记录施肥 / 用药'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('待执行打卡方案 (${duePlans.length})',
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (duePlans.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('暂无到期打卡任务，可在「植物管理」中为作物创建打卡方案。'),
            ),
          )
        else
          ...duePlans.map((plan) {
            final plantName = plantMap[plan.plantId]?.name ?? '未知植物';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text('$plantName · ${plan.title}'),
                subtitle: Text(
                    '${plan.inputNameSnapshot} | ${plan.dosageAmount} ${plan.dosageUnit} | 每 ${plan.intervalDays} 天'),
                trailing: FilledButton(
                  onPressed: () async {
                    await provider.executeCarePlan(plan);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('已完成打卡: ${plan.title}')),
                      );
                    }
                  },
                  child: const Text('一键打卡'),
                ),
              ),
            );
          }),
        if (phiWarnings.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('农药/调节剂安全间隔期 (PHI) 提醒',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          ...phiWarnings.map(
            (w) => Card(
              color: Theme.of(context).colorScheme.errorContainer,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(Icons.health_and_safety,
                    color: Theme.of(context).colorScheme.error),
                title: Text('${w.plantName} 处于安全间隔期内'),
                subtitle: Text('安全采收日期: ${dateFmt.format(w.safeDate)} 之后'),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 170,
      child: Card(
        color: highlight ? cs.primaryContainer : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: cs.primary),
              const SizedBox(height: 8),
              Text(value, style: Theme.of(context).textTheme.headlineSmall),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
