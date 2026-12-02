import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/models/care_plan.dart';
import '../../providers/agro_provider.dart';
import '../widgets/confirm_delete_dialog.dart';

class CarePlansScreen extends StatelessWidget {
  const CarePlansScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final plans = provider.carePlans;
    final plantMap = {for (final p in provider.plants) p.id: p.name};
    final dateFmt = DateFormat('yyyy-MM-dd');

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => provider.syncNow(),
        child: plans.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 100),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.event_repeat,
                            size: 52, color: Colors.grey),
                        const SizedBox(height: 12),
                        const Text('暂无独立打卡方案'),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => showCarePlanDialog(context),
                          icon: const Icon(Icons.add),
                          label: const Text('新建打卡方案'),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : ReorderableListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 80),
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
                  final targetNames = plan.plantIds
                      .map((id) => plantMap[id])
                      .whereType<String>()
                      .toList();
                  final targetsStr = targetNames.isEmpty
                      ? '未指定植物'
                      : targetNames.join('、');
                  final deadlineStr = plan.deadlineAt != null
                      ? ' · 截止 ${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(plan.deadlineAt!))}'
                      : '';

                  return Card(
                    key: ValueKey(plan.id),
                    color: overdue
                        ? Theme.of(context).colorScheme.errorContainer
                        : null,
                    margin: const EdgeInsets.only(bottom: 6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          showCarePlanDialog(context, existing: plan),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            ReorderableDragStartListener(
                              index: idx,
                              child: const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: Icon(Icons.drag_handle, size: 20),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${plan.title}${plan.isCompleted ? " (已完成)" : ""}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '对象(${targetNames.length}): $targetsStr',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${plan.inputNameSnapshot} · ${plan.dosageAmount} ${plan.dosageUnit} · ${plan.progressSummary}$deadlineStr${overdue ? " · 已过期" : ""}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton.tonal(
                              onPressed: targetNames.isEmpty
                                  ? null
                                  : () async {
                                      await provider.executeCarePlan(plan);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            duration: const Duration(milliseconds: 1200),
                                            content: Text(
                                                '已完成打卡: ${plan.title} (${targetNames.length}个对象)'),
                                          ),
                                        );
                                      }
                                    },
                              child: const Text('打卡'),
                            ),
                            IconButton(
                              icon:
                                  const Icon(Icons.delete_outline, size: 18),
                              onPressed: () async {
                                if (await confirmDeleteDialog(context, title: '删除打卡方案', content: '确认删除打卡方案「${plan.title}」吗？')) {
                                  await provider.deleteCarePlan(plan.id);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCarePlanDialog(context),
        icon: const Icon(Icons.add),
        label: const Text('新建打卡方案'),
      ),
    );
  }

  static Future<void> showCarePlanDialog(
    BuildContext context, {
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

    final selectedPlantIds = <String>{
      if (existing != null)
        ...existing.plantIds
            .where((id) => provider.plants.any((p) => p.id == id))
      else if (provider.plants.isNotEmpty)
        provider.plants.first.id,
    };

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
            title: Text(existing == null ? '新建独立打卡方案' : '编辑打卡方案'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                          labelText: '方案名称 * (如：生长期统一追肥)'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text('适用植物 (${selectedPlantIds.length})',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 13)),
                        const Spacer(),
                        TextButton(
                          onPressed: () => setState(() {
                            selectedPlantIds
                                .addAll(provider.plants.map((p) => p.id));
                          }),
                          child: const Text('全选'),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => selectedPlantIds.clear()),
                          child: const Text('清空'),
                        ),
                      ],
                    ),
                    if (provider.plants.isEmpty)
                      const Text('暂无植物，请先在「管理」页面添加植物。',
                          style: TextStyle(fontSize: 12))
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: provider.plants.map((pl) {
                          final sel = selectedPlantIds.contains(pl.id);
                          return FilterChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(pl.name,
                                style: const TextStyle(fontSize: 12)),
                            selected: sel,
                            onSelected: (v) => setState(() {
                              if (v) {
                                selectedPlantIds.add(pl.id);
                              } else {
                                selectedPlantIds.remove(pl.id);
                              }
                            }),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 10),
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
                                const InputDecoration(labelText: '单株/每次用量'),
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
                          decoration:
                              InputDecoration(labelText: '目标总用量 ($unit)'),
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
                onPressed: (safeInputId == null || selectedPlantIds.isEmpty)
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
                        final defaultSort =
                            existing?.sortOrder ?? provider.carePlans.length;
                        await provider.saveCarePlan(CarePlan(
                          id: existing?.id ?? provider.repo.newId(),
                          plantIds: selectedPlantIds.toList(),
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
}
