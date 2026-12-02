import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'care_plans_screen.dart';
import '../../data/models/harvest_log.dart';
import '../../data/models/plant.dart';
import '../../providers/agro_provider.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/manual_application_dialog.dart';

class PlantsScreen extends StatelessWidget {
  const PlantsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final dateFmt = DateFormat('yyyy-MM-dd');

    return Scaffold(
      body: provider.plants.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.eco_outlined, size: 56, color: Colors.grey),
                  const SizedBox(height: 12),
                  const Text('还没有添加植物或作物'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => _showPlantDialog(context),
                    icon: const Icon(Icons.add),
                    label: const Text('添加第一个植物/作物'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: () => provider.syncNow(),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(10),
                itemCount: provider.plants.length,
                itemBuilder: (context, index) {
                  final plant = provider.plants[index];
                  final safeDate =
                      provider.activeSafeHarvestDateForPlant(plant.id);
                  final plantPlans = provider.carePlans
                      .where((c) => c.targetsPlant(plant.id) && c.enabled)
                      .toList();
                  final firstPlan = plantPlans.firstOrNull;

                  return Card(
                    color: (firstPlan != null && firstPlan.isOverdue)
                        ? Theme.of(context).colorScheme.errorContainer
                        : null,
                    margin: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PlantDetailScreen(plantId: plant.id),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              child: Text(plant.name.isNotEmpty
                                  ? plant.name[0]
                                  : '?'),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(plant.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14)),
                                      if (plant.variety.isNotEmpty)
                                        Text('(${plant.variety})',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall),
                                      if (safeDate != null)
                                        Chip(
                                          visualDensity: VisualDensity.compact,
                                          label: Text(
                                              '安全期至 ${dateFmt.format(safeDate)}',
                                              style: const TextStyle(
                                                  fontSize: 10)),
                                          backgroundColor: Theme.of(context)
                                              .colorScheme
                                              .errorContainer,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${plant.environment.isNotEmpty ? "${_envLabel(plant.environment)} · " : ""}${plant.location.isNotEmpty ? "${plant.location} · " : ""}定植 ${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(plant.plantedDate))} (${plant.daysSincePlanted}天)',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                  if (firstPlan != null) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      '首选方案: ${firstPlan.title} (${firstPlan.progressSummary}${firstPlan.isOverdue ? " · 已过期" : ""})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (firstPlan != null) ...[
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                onPressed: () async {
                                  await provider.executeCarePlan(firstPlan);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                                      SnackBar(
                                          duration: const Duration(milliseconds: 1200),
                                          content: Text(
                                              '已打卡: ${plant.name} - ${firstPlan.title}')),
                                    );
                                  }
                                },
                                child: const Text('打卡'),
                              ),
                            ],
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right, size: 18),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPlantDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('新增植物'),
      ),
    );
  }

  static String _envLabel(String env) {
    switch (env) {
      case 'pot':
        return '盆栽';
      case 'garden_bed':
        return '花坛/菜畦';
      case 'greenhouse':
        return '温室大棚';
      case 'orchard':
        return '果园';
      case 'field':
        return '大田';
      default:
        return env;
    }
  }

  static Future<void> _showPlantDialog(BuildContext context,
      {Plant? existing}) async {
    final provider = context.read<AgroProvider>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final varietyCtrl = TextEditingController(text: existing?.variety ?? '');
    final locCtrl = TextEditingController(text: existing?.location ?? '');
    final qtyCtrl =
        TextEditingController(text: (existing?.quantity ?? 1).toString());
    final areaCtrl =
        TextEditingController(text: existing?.areaSqm?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String env = existing?.environment ?? '';
    String stage = existing?.growthStage ?? '';
    DateTime plantedDate = existing != null
        ? DateTime.fromMillisecondsSinceEpoch(existing.plantedDate)
        : DateTime.now();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? '新增植物 / 作物' : '编辑植物'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: '植物/作物名称 *'),
                  ),
                  TextField(
                    controller: varietyCtrl,
                    decoration: const InputDecoration(labelText: '品种 / 学名'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: env,
                    decoration: const InputDecoration(labelText: '种植环境 (可选)'),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('不指定 (可选)')),
                      DropdownMenuItem(value: 'pot', child: Text('盆栽 (园艺)')),
                      DropdownMenuItem(
                          value: 'garden_bed', child: Text('花坛/菜畦')),
                      DropdownMenuItem(
                          value: 'greenhouse', child: Text('温室大棚')),
                      DropdownMenuItem(value: 'orchard', child: Text('果园')),
                      DropdownMenuItem(value: 'field', child: Text('大田 (农业)')),
                    ],
                    onChanged: (v) => setState(() => env = v ?? env),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: stage,
                    decoration: const InputDecoration(labelText: '当前生长阶段 (可选)'),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('不指定 (可选)')),
                      DropdownMenuItem(value: 'seedling', child: Text('育苗期')),
                      DropdownMenuItem(
                          value: 'vegetative', child: Text('营养生长期')),
                      DropdownMenuItem(value: 'flowering', child: Text('花期')),
                      DropdownMenuItem(value: 'fruiting', child: Text('结果/膨果期')),
                      DropdownMenuItem(value: 'dormant', child: Text('休眠期')),
                      DropdownMenuItem(value: 'harvested', child: Text('已采收')),
                    ],
                    onChanged: (v) => setState(() => stage = v ?? stage),
                  ),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(labelText: '位置 / 地块 / 盆号'),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: '株数'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: areaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: '面积 (㎡ 可选)'),
                        ),
                      ),
                    ],
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('播种 / 定植日期'),
                    subtitle:
                        Text(DateFormat('yyyy-MM-dd').format(plantedDate)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: plantedDate,
                        firstDate: DateTime(1990),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (d != null) setState(() => plantedDate = d);
                    },
                  ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: '备注'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final now = provider.repo.nowMs();
                final plant = Plant(
                  id: existing?.id ?? provider.repo.newId(),
                  name: name,
                  variety: varietyCtrl.text.trim(),
                  environment: env,
                  location: locCtrl.text.trim(),
                  plantedDate: plantedDate.millisecondsSinceEpoch,
                  growthStage: stage,
                  quantity: int.tryParse(qtyCtrl.text.trim()) ?? 1,
                  areaSqm: double.tryParse(areaCtrl.text.trim()),
                  notes: notesCtrl.text.trim(),
                  createdAt: existing?.createdAt ?? now,
                  updatedAt: now,
                );
                await provider.savePlant(plant);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }
}

class PlantDetailScreen extends StatelessWidget {
  final String plantId;
  const PlantDetailScreen({super.key, required this.plantId});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final plant = provider.plants.where((p) => p.id == plantId).firstOrNull;
    if (plant == null) {
      return const Scaffold(body: Center(child: Text('植物不存在或已删除')));
    }

    final plans =
        provider.carePlans.where((c) => c.targetsPlant(plant.id)).toList();
    final logs =
        provider.applicationLogs.where((l) => l.plantId == plant.id).toList();
    final harvests =
        provider.harvestLogs.where((h) => h.plantId == plant.id).toList();
    final safeDate = provider.activeSafeHarvestDateForPlant(plant.id);
    final dateFmt = DateFormat('yyyy-MM-dd');

    return Scaffold(
      appBar: AppBar(
        title: Text(plant.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () =>
                PlantsScreen._showPlantDialog(context, existing: plant),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (await confirmDeleteDialog(context, title: '删除植物', content: '确认删除植物「${plant.name}」吗？')) {
                await provider.deletePlant(plant.id);
                if (context.mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          if (safeDate != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: ListTile(
                  leading: const Icon(Icons.warning_amber_rounded),
                  title: const Text('当前处于安全间隔期 (PHI)'),
                  subtitle: Text('建议 ${dateFmt.format(safeDate)} 后采收'),
                ),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => CarePlansScreen.showCarePlanDialog(context),
                icon: const Icon(Icons.event_repeat, size: 18),
                label: const Text('新建打卡方案'),
              ),
              OutlinedButton.icon(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) =>
                      ManualApplicationDialog(initialPlantId: plant.id),
                ),
                icon: const Icon(Icons.edit_note, size: 18),
                label: const Text('手动记录肥/药'),
              ),
              OutlinedButton.icon(
                onPressed: () => _showHarvestDialog(context, plant),
                icon: const Icon(Icons.shopping_basket_outlined, size: 18),
                label: const Text('记录采收'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('打卡方案 (${plans.length})',
                  style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(width: 8),
              Text('点击方案可编辑（独立打卡方案关联此植物）',
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 6),
          if (plans.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('暂无打卡方案，点击上方「新建打卡方案」即可一键记录施肥/用药。'),
              ),
            )
          else
            ...plans.map((plan) {
              final overdue = plan.isOverdue;
              final deadlineStr = plan.deadlineAt != null
                  ? ' · 截止 ${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(plan.deadlineAt!))}'
                  : '';
              return Card(
                color: overdue
                    ? Theme.of(context).colorScheme.errorContainer
                    : null,
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  onTap: () => CarePlansScreen.showCarePlanDialog(context,
                      existing: plan),
                  title: Text(
                      '${plan.title}${plan.isCompleted ? " (已完成)" : ""}'),
                  subtitle: Text(
                    '${plan.inputNameSnapshot} · ${plan.dosageAmount} ${plan.dosageUnit} · ${plan.progressSummary}$deadlineStr${overdue ? " · 已过期" : ""}',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () => provider.executeCarePlan(plan),
                    child: const Text('打卡'),
                  ),
                ),
              );
            }),
          const SizedBox(height: 12),
          Text('施肥与用药记录 (${logs.length})',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          ...logs.take(30).map((log) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  leading: Icon(log.isFertilizer
                      ? Icons.local_florist_outlined
                      : Icons.medication_outlined),
                  title: Text(log.inputNameSnapshot),
                  subtitle: Text(
                    '${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(log.appliedAt))} · '
                    '${log.amount} ${log.unit} (折算 ${log.resolvedMassGrams.toStringAsFixed(2)} g) · '
                    '${log.source == "check_in" ? "打卡" : "手动"}',
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () async {
                      if (await confirmDeleteDialog(context, title: '删除记录', content: '确认删除「${log.inputNameSnapshot}」的记录吗？')) {
                        await provider.deleteApplicationLog(log.id);
                      }
                    },
                  ),
                ),
              )),
          if (harvests.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('采收记录 (${harvests.length})',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            ...harvests.map((h) => Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    leading: const Icon(Icons.inventory_2_outlined),
                    title: Text('${h.quantity} ${h.unit} (等级 ${h.qualityGrade})'),
                    subtitle: Text(dateFmt.format(
                        DateTime.fromMillisecondsSinceEpoch(h.harvestedAt))),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () async {
                        if (await confirmDeleteDialog(context, title: '删除采收记录', content: '确认删除这条采收记录吗？')) {
                          await provider.deleteHarvestLog(h.id);
                        }
                      },
                    ),
                  ),
                )),
          ],
        ],
      ),
    );
  }

  Future<void> _showHarvestDialog(BuildContext context, Plant plant) async {
    final provider = context.read<AgroProvider>();
    final qtyCtrl = TextEditingController(text: '1.0');
    String unit = 'kg';
    String grade = 'A';
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('记录 ${plant.name} 采收'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: '采收量'),
            ),
            DropdownButtonFormField<String>(
              value: unit,
              decoration: const InputDecoration(labelText: '单位'),
              items: const [
                DropdownMenuItem(value: 'kg', child: Text('kg')),
                DropdownMenuItem(value: 'g', child: Text('g')),
                DropdownMenuItem(value: '个', child: Text('个')),
              ],
              onChanged: (v) => unit = v ?? 'kg',
            ),
            DropdownButtonFormField<String>(
              value: grade,
              decoration: const InputDecoration(labelText: '品质等级'),
              items: const [
                DropdownMenuItem(value: 'A', child: Text('A 级')),
                DropdownMenuItem(value: 'B', child: Text('B 级')),
                DropdownMenuItem(value: 'C', child: Text('C 级')),
              ],
              onChanged: (v) => grade = v ?? 'A',
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () async {
              final now = provider.repo.nowMs();
              await provider.saveHarvestLog(HarvestLog(
                id: provider.repo.newId(),
                plantId: plant.id,
                harvestedAt: now,
                quantity: double.tryParse(qtyCtrl.text.trim()) ?? 0,
                unit: unit,
                qualityGrade: grade,
                createdAt: now,
                updatedAt: now,
              ));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }
}
