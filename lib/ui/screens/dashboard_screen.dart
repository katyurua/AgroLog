import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import '../widgets/check_in_feedback.dart';
import '../widgets/manual_application_dialog.dart';
import '../widgets/tank_mix_dialog.dart';

class DashboardScreen extends StatelessWidget {
  final ValueChanged<int>? onNavigateTab;
  const DashboardScreen({super.key, this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final duePlans = provider.carePlans.where((p) => p.isDueNow).toList();
    final plantMap = {for (final p in provider.plants) p.id: p};
    final dateFmt = DateFormat('yyyy-MM-dd');

    final phiWarnings = <({String plantName, DateTime safeDate})>[];
    for (final plant in provider.plants) {
      final safeDate = provider.activeSafeHarvestDateForPlant(plant.id);
      if (safeDate != null) {
        phiWarnings.add((plantName: plant.name, safeDate: safeDate));
      }
    }

    return RefreshIndicator(
      onRefresh: () => provider.syncNow(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10),
        children: [
          if (provider.syncStatusMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onNavigateTab?.call(5),
                  child: ListTile(
                    leading: const Icon(Icons.cloud_done_outlined, size: 20),
                    title: Text(provider.syncStatusMessage,
                        style: const TextStyle(fontSize: 13)),
                    subtitle: provider.lastSyncTime != null
                        ? Text(
                            '上次同步: ${DateFormat('MM-dd HH:mm').format(provider.lastSyncTime!)} (点击查看设置)',
                            style: const TextStyle(fontSize: 11),
                          )
                        : null,
                    trailing: const Icon(Icons.chevron_right, size: 18),
                  ),
                ),
              ),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 600 ? 3 : 2;
              final spacing = 8.0;
              final cardWidth =
                  (constraints.maxWidth - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.eco,
                    label: '在管植物',
                    value: '${provider.plants.length}',
                    onTap: () => onNavigateTab?.call(2),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.event_repeat,
                    label: '待打卡方案',
                    value: '${duePlans.length}',
                    highlight: duePlans.isNotEmpty,
                    onTap: () => onNavigateTab?.call(1),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.warning_amber_rounded,
                    label: '安全期预警',
                    value: '${phiWarnings.length}',
                    highlight: phiWarnings.isNotEmpty,
                    onTap: () => onNavigateTab?.call(2),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.photo_camera_outlined,
                    label: '图像日志',
                    value: '${provider.photoLogs.length}',
                    onTap: () => onNavigateTab?.call(4),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.science_outlined,
                    label: '肥药库',
                    value:
                        '${provider.macroFertilizers.length + provider.microFertilizers.length + provider.growthRegulators.length + provider.pesticides.length}',
                    onTap: () => onNavigateTab?.call(2),
                  ),
                  _StatCard(
                    width: cardWidth,
                    icon: Icons.bar_chart_outlined,
                    label: '施肥统计',
                    value: '${provider.applicationLogs.length}条',
                    onTap: () => onNavigateTab?.call(3),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  onPressed: provider.plants.isEmpty
                      ? null
                      : () => showDialog(
                            context: context,
                            builder: (_) => const ManualApplicationDialog(),
                          ),
                  icon: const Icon(Icons.add_task, size: 18),
                  label: const Text(
                    '手动记录',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  onPressed: provider.plants.isEmpty
                      ? null
                      : () => showDialog(
                            context: context,
                            builder: (_) => const TankMixDialog(),
                          ),
                  icon: const Icon(Icons.science_outlined, size: 18),
                  label: const Text(
                    '混配批量记录',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('待执行打卡方案 (${duePlans.length})',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          if (duePlans.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('暂无到期打卡任务，可在「打卡」页面新建或管理方案。',
                    style: TextStyle(fontSize: 13)),
              ),
            )
          else
            ...duePlans.map((plan) {
              final targetNames = plan.plantIds
                  .map((id) => plantMap[id]?.name)
                  .whereType<String>()
                  .toList();
              final plantLabel =
                  targetNames.isEmpty ? '未指定植物' : targetNames.join('、');
              final overdue = plan.isOverdue;
              final deadlineText = plan.deadlineAt != null
                  ? ' · 截止 ${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(plan.deadlineAt!))}'
                  : '';
              return Card(
                color: overdue
                    ? Theme.of(context).colorScheme.errorContainer
                    : null,
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  leading: Icon(
                    overdue
                        ? Icons.warning_amber_rounded
                        : Icons.notifications_active_outlined,
                    size: 20,
                  ),
                  title: Text('${plan.title} ($plantLabel)'),
                  subtitle: Text(
                      '${plan.inputNameSnapshot} | ${plan.dosageAmount} ${plan.dosageUnit} | ${plan.progressSummary}$deadlineText${overdue ? " (已过期)" : ""}'),
                  trailing: CheckInButton(
                    enabled: targetNames.isNotEmpty,
                    feedbackLabel: '已打卡: ${plan.title} (${targetNames.length}个对象)',
                    onPressed: () => provider.executeCarePlan(plan),
                  ),
                ),
              );
            }),
          if (phiWarnings.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('农药/调节剂安全间隔期 (PHI) 提醒',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            ...phiWarnings.map(
              (w) => Card(
                color: Theme.of(context).colorScheme.errorContainer,
                margin: const EdgeInsets.only(bottom: 6),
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
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final double? width;
  final IconData icon;
  final String label;
  final String value;
  final bool highlight;
  final VoidCallback? onTap;

  const _StatCard({
    this.width,
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Card(
        color: highlight ? cs.primaryContainer : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Icon(icon, color: cs.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold)),
                      Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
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
