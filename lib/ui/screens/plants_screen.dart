import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/models/care_plan.dart';
import '../../data/models/harvest_log.dart';
import '../../data/models/plant.dart';
import '../../providers/agro_provider.dart';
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
                      .where((c) => c.plantId == plant.id && c.enabled)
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
                                    '${_envLabel(plant.environment)}${plant.location.isNotEmpty ? " · ${plant.location}" : ""} · 定植 ${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(plant.plantedDate))} (${plant.daysSincePlanted}天)',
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
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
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
    String env = existing?.environment ?? 'garden_bed';
    String stage = existing?.growthStage ?? 'vegetative';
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
                    decoration: const InputDecoration(labelText: '种植环境'),
                    items: const [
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
                    decoration: const InputDecoration(labelText: '当前生长阶段'),
                    items: const [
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
        provider.carePlans.where((c) => c.plantId == plant.id).toList();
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
              await provider.deletePlant(plant.id);
              if (context.mounted) Navigator.pop(context);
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
                onPressed: () => _showCarePlanDialog(context, plant),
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
              Text('点击方案可编辑 · 拖动左侧图标排序（第1位显示在植物卡片）',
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
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: plans.length,
              onReorder: (oldIndex, newIndex) async {
                final list = List<CarePlan>.from(plans);
                if (newIndex > oldIndex) newIndex -= 1;
                final moved = list.removeAt(oldIndex);
                list.insert(newIndex, moved);
                await provider.reorderCarePlans(list);
              },
              itemBuilder: (_, idx) {
                final plan = plans[idx];
                final overdue = plan.isOverdue;
                final deadlineStr = plan.deadlineAt != null
                    ? ' · 截止 ${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(plan.deadlineAt!))}'
                    : '';
                return Card(
                  key: ValueKey(plan.id),
                  color: overdue
                      ? Theme.of(context).colorScheme.errorContainer
                      : null,
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    onTap: () =>
                        _showCarePlanDialog(context, plant, existing: plan),
                    leading: ReorderableDragStartListener(
                      index: idx,
                      child: const Icon(Icons.drag_handle),
                    ),
                    title: Text(
                        '${idx == 0 ? "★ " : ""}${plan.title}${plan.isCompleted ? " (已完成)" : ""}'),
                    subtitle: Text(
                      '${plan.inputNameSnapshot} · ${plan.dosageAmount} ${plan.dosageUnit} · ${plan.progressSummary}$deadlineStr${overdue ? " · 已过期" : ""}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FilledButton.tonal(
                          onPressed: () => provider.executeCarePlan(plan),
                          child: const Text('打卡'),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () => provider.deleteCarePlan(plan.id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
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
                    onPressed: () => provider.deleteApplicationLog(log.id),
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
                      onPressed: () => provider.deleteHarvestLog(h.id),
                    ),
                  ),
                )),
          ],
        ],
      ),
    );
  }

  Future<void> _showCarePlanDialog(
    BuildContext context,
    Plant plant, {
    CarePlan? existing,
  }) async {
    final provider = context.read<AgroProvider>();
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final amountCtrl = TextEditingController(
        text: (existing?.dosageAmount ?? 10).toString());
    final waterCtrl = TextEditingController(
        text: (existing?.waterVolumeLiters ?? 10).toString());
    final intervalCtrl = TextEditingController(
        text: (existing?.intervalDays ?? 7).toString());
    final targetAmtCtrl = TextEditingController(
        text: (existing?.targetTotalAmount ?? 100).toString());
    final targetCntCtrl = TextEditingController(
        text: (existing?.targetCount ?? 5).toString());

    String inputType = existing?.inputType ?? 'macro_fertilizer';
    String? inputId = existing?.inputId ??
        (provider.macroFertilizers.isNotEmpty
            ? provider.macroFertilizers.first.id
            : null);
    String unit = existing?.dosageUnit ?? 'g';
    String planMode = existing?.planMode ?? 'interval';
    DateTime deadline = existing?.deadlineAt != null
        ? DateTime.fromMillisecondsSinceEpoch(existing!.deadlineAt!)
        : DateTime.now().add(const Duration(days: 30));

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final items = switch (inputType) {
            'macro_fertilizer' => provider.macroFertilizers
                .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
                .toList(),
            'micro_fertilizer' => provider.microFertilizers
                .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
                .toList(),
            'growth_regulator' => provider.growthRegulators
                .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
                .toList(),
            _ => provider.pesticides
                .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
                .toList(),
          };
          final safeInputId = items.any((i) => i.value == inputId)
              ? inputId
              : (items.isNotEmpty ? items.first.value : null);

          return AlertDialog(
            title: Text(existing == null
                ? '为 ${plant.name} 新建打卡方案'
                : '编辑打卡方案'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                          labelText: '方案名称 * (如：生长期追肥)'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: inputType,
                      decoration: const InputDecoration(labelText: '投入品类型'),
                      items: const [
                        DropdownMenuItem(
                            value: 'macro_fertilizer', child: Text('大量元素肥料')),
                        DropdownMenuItem(
                            value: 'micro_fertilizer', child: Text('中微量元素肥料')),
                        DropdownMenuItem(
                            value: 'growth_regulator', child: Text('生长调节剂')),
                        DropdownMenuItem(value: 'pesticide', child: Text('农药')),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          inputType = v;
                          inputId = switch (v) {
                            'macro_fertilizer' =>
                              provider.macroFertilizers.firstOrNull?.id,
                            'micro_fertilizer' =>
                              provider.microFertilizers.firstOrNull?.id,
                            'growth_regulator' =>
                              provider.growthRegulators.firstOrNull?.id,
                            _ => provider.pesticides.firstOrNull?.id,
                          };
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: safeInputId,
                      decoration: const InputDecoration(labelText: '选择产品'),
                      items: items,
                      onChanged: (v) => setState(() => inputId = v),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: amountCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true),
                            decoration:
                                const InputDecoration(labelText: '单次用量/倍率'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: unit,
                            decoration: const InputDecoration(labelText: '单位'),
                            items: const [
                              DropdownMenuItem(value: 'g', child: Text('g')),
                              DropdownMenuItem(value: 'ml', child: Text('ml')),
                              DropdownMenuItem(
                                  value: 'ratio', child: Text('倍率')),
                              DropdownMenuItem(
                                  value: 'ppm', child: Text('ppm')),
                            ],
                            onChanged: (v) => setState(() => unit = v ?? 'g'),
                          ),
                        ),
                      ],
                    ),
                    if (unit == 'ratio' || unit == 'ppm')
                      TextField(
                        controller: waterCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            const InputDecoration(labelText: '默认兑水量 (L)'),
                      ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: planMode,
                      decoration: const InputDecoration(labelText: '打卡模式'),
                      items: const [
                        DropdownMenuItem(
                            value: 'interval', child: Text('间隔模式 (每N天打卡)')),
                        DropdownMenuItem(
                            value: 'target_amount',
                            child: Text('总量 + 截止日期模式')),
                        DropdownMenuItem(
                            value: 'target_count', child: Text('次数 + 截止日期模式')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => planMode = v);
                      },
                    ),
                    if (planMode == 'interval')
                      TextField(
                        controller: intervalCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: '打卡间隔 (天)'),
                      )
                    else ...[
                      if (planMode == 'target_amount')
                        TextField(
                          controller: targetAmtCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                              labelText: '目标总用量 ($unit)'),
                        )
                      else
                        TextField(
                          controller: targetCntCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: '目标打卡次数'),
                        ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('截止日期'),
                        subtitle:
                            Text(DateFormat('yyyy-MM-dd').format(deadline)),
                        trailing: const Icon(Icons.calendar_today),
                        onTap: () async {
                          final d = await showDatePicker(
                            context: ctx,
                            initialDate: deadline,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (d != null) setState(() => deadline = d);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('取消')),
              FilledButton(
                onPressed: safeInputId == null
                    ? null
                    : () async {
                        final title = titleCtrl.text.trim();
                        if (title.isEmpty) return;
                        String snap = '';
                        if (inputType == 'macro_fertilizer') {
                          snap = provider.macroFertilizers
                                  .where((e) => e.id == safeInputId)
                                  .firstOrNull
                                  ?.name ??
                              '';
                        } else if (inputType == 'micro_fertilizer') {
                          snap = provider.microFertilizers
                                  .where((e) => e.id == safeInputId)
                                  .firstOrNull
                                  ?.name ??
                              '';
                        } else if (inputType == 'growth_regulator') {
                          snap = provider.growthRegulators
                                  .where((e) => e.id == safeInputId)
                                  .firstOrNull
                                  ?.name ??
                              '';
                        } else {
                          snap = provider.pesticides
                                  .where((e) => e.id == safeInputId)
                                  .firstOrNull
                                  ?.name ??
                              '';
                        }
                        final now = provider.repo.nowMs();
                        final defaultSort = existing?.sortOrder ??
                            provider.carePlans
                                .where((c) => c.plantId == plant.id)
                                .length;
                        await provider.saveCarePlan(CarePlan(
                          id: existing?.id ?? provider.repo.newId(),
                          plantId: plant.id,
                          title: title,
                          inputType: inputType,
                          inputId: safeInputId,
                          inputNameSnapshot: snap,
                          dosageAmount:
                              double.tryParse(amountCtrl.text.trim()) ?? 10,
                          dosageUnit: unit,
                          waterVolumeLiters: (unit == 'ratio' || unit == 'ppm')
                              ? double.tryParse(waterCtrl.text.trim())
                              : null,
                          planMode: planMode,
                          intervalDays:
                              int.tryParse(intervalCtrl.text.trim()) ?? 7,
                          targetTotalAmount: planMode == 'target_amount'
                              ? double.tryParse(targetAmtCtrl.text.trim())
                              : null,
                          completedAmount: existing?.completedAmount ?? 0.0,
                          targetCount: planMode == 'target_count'
                              ? int.tryParse(targetCntCtrl.text.trim())
                              : null,
                          completedCount: existing?.completedCount ?? 0,
                          deadlineAt: planMode == 'interval'
                              ? null
                              : deadline.millisecondsSinceEpoch,
                          sortOrder: defaultSort,
                          lastExecutedAt: existing?.lastExecutedAt,
                          enabled: existing?.enabled ?? true,
                          createdAt: existing?.createdAt ?? now,
                          updatedAt: now,
                        ));
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                child: Text(existing == null ? '创建方案' : '保存修改'),
              ),
            ],
          );
        },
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
