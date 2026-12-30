import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';

class _MixItemDraft {
  String inputType;
  String? inputId;
  final TextEditingController amountCtrl;
  String unit;

  _MixItemDraft({
    required this.inputType,
    this.inputId,
    required String initialAmount,
    required this.unit,
  }) : amountCtrl = TextEditingController(text: initialAmount);

  void dispose() => amountCtrl.dispose();
}

/// 批量混配记录弹窗 (Tank Mix Dialog)
/// 允许一次选择多株植物与多种投入品，共享同一兑水量批量生成记录。
class TankMixDialog extends StatefulWidget {
  const TankMixDialog({super.key});

  @override
  State<TankMixDialog> createState() => _TankMixDialogState();
}

class _TankMixDialogState extends State<TankMixDialog> {
  final Set<String> _selectedPlantIds = {};
  final List<_MixItemDraft> _drafts = [];
  final _waterCtrl = TextEditingController(text: '10');
  final _notesCtrl = TextEditingController();
  DateTime _appliedAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    final provider = context.read<AgroProvider>();
    if (provider.plants.isNotEmpty) {
      _selectedPlantIds.add(provider.plants.first.id);
    }
    _addDefaultDraft(provider);
  }

  void _addDefaultDraft(AgroProvider provider) {
    if (provider.macroFertilizers.isNotEmpty) {
      _drafts.add(_MixItemDraft(
        inputType: 'macro_fertilizer',
        inputId: provider.macroFertilizers.first.id,
        initialAmount: '10',
        unit: 'g',
      ));
    } else if (provider.microFertilizers.isNotEmpty) {
      _drafts.add(_MixItemDraft(
        inputType: 'micro_fertilizer',
        inputId: provider.microFertilizers.first.id,
        initialAmount: '5',
        unit: 'g',
      ));
    } else if (provider.pesticides.isNotEmpty) {
      final p = provider.pesticides.first;
      _drafts.add(_MixItemDraft(
        inputType: 'pesticide',
        inputId: p.id,
        initialAmount: p.defaultDosageValue.toString(),
        unit: p.defaultDosageMode,
      ));
    } else if (provider.growthRegulators.isNotEmpty) {
      final g = provider.growthRegulators.first;
      _drafts.add(_MixItemDraft(
        inputType: 'growth_regulator',
        inputId: g.id,
        initialAmount: g.defaultDosageValue.toString(),
        unit: g.defaultDosageMode,
      ));
    }
  }

  List<DropdownMenuItem<String>> _itemsForType(
    AgroProvider provider,
    String inputType,
  ) {
    switch (inputType) {
      case 'macro_fertilizer':
        return provider.macroFertilizers
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
      case 'micro_fertilizer':
        return provider.microFertilizers
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
      case 'growth_regulator':
        return provider.growthRegulators
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
      case 'pesticide':
        return provider.pesticides
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
      default:
        return [];
    }
  }

  String? _firstIdForType(AgroProvider provider, String inputType) {
    switch (inputType) {
      case 'macro_fertilizer':
        return provider.macroFertilizers.isNotEmpty
            ? provider.macroFertilizers.first.id
            : null;
      case 'micro_fertilizer':
        return provider.microFertilizers.isNotEmpty
            ? provider.microFertilizers.first.id
            : null;
      case 'growth_regulator':
        return provider.growthRegulators.isNotEmpty
            ? provider.growthRegulators.first.id
            : null;
      case 'pesticide':
        return provider.pesticides.isNotEmpty
            ? provider.pesticides.first.id
            : null;
      default:
        return null;
    }
  }

  @override
  void dispose() {
    for (final d in _drafts) {
      d.dispose();
    }
    _waterCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final dateFmt = DateFormat('yyyy-MM-dd');

    return AlertDialog(
      title: const Text('混配批量记录 (Tank Mix)'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('目标植物/作物 (${_selectedPlantIds.length})',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: provider.plants.map((plant) {
                  final selected = _selectedPlantIds.contains(plant.id);
                  return FilterChip(
                    label: Text(plant.name),
                    selected: selected,
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedPlantIds.add(plant.id);
                        } else {
                          _selectedPlantIds.remove(plant.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _waterCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: '共享兑水量 (L)',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _appliedAt,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (picked != null) setState(() => _appliedAt = picked);
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(dateFmt.format(_appliedAt)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text('混配清单 (${_drafts.length} 项)',
                        style: Theme.of(context).textTheme.labelLarge),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _addDefaultDraft(provider)),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('添加投入品'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (_drafts.isEmpty)
                const Text('请先在肥药库添加投入品后再进行混配记录。',
                    style: TextStyle(fontSize: 13))
              else
                ...List.generate(_drafts.length, (i) {
                  final d = _drafts[i];
                  final productItems = _itemsForType(provider, d.inputType);
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: d.inputType,
                                  isDense: true,
                                  decoration:
                                      const InputDecoration(labelText: '类型'),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'macro_fertilizer',
                                        child: Text('大量元素')),
                                    DropdownMenuItem(
                                        value: 'micro_fertilizer',
                                        child: Text('中微量元素')),
                                    DropdownMenuItem(
                                        value: 'growth_regulator',
                                        child: Text('调节剂')),
                                    DropdownMenuItem(
                                        value: 'pesticide', child: Text('农药')),
                                  ],
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() {
                                      d.inputType = v;
                                      d.inputId = _firstIdForType(provider, v);
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                tooltip: '移除',
                                onPressed: _drafts.length <= 1
                                    ? null
                                    : () {
                                        setState(() {
                                          final removed = _drafts.removeAt(i);
                                          removed.dispose();
                                        });
                                      },
                                icon: const Icon(Icons.close, size: 18),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<String>(
                                  value: productItems.any(
                                          (item) => item.value == d.inputId)
                                      ? d.inputId
                                      : null,
                                  isDense: true,
                                  decoration:
                                      const InputDecoration(labelText: '产品'),
                                  items: productItems,
                                  onChanged: (v) =>
                                      setState(() => d.inputId = v),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: d.amountCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: '用量',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              SizedBox(
                                width: 76,
                                child: DropdownButtonFormField<String>(
                                  value: d.unit,
                                  isDense: true,
                                  decoration:
                                      const InputDecoration(labelText: '单位'),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'g', child: Text('g')),
                                    DropdownMenuItem(
                                        value: 'kg', child: Text('kg')),
                                    DropdownMenuItem(
                                        value: 'ml', child: Text('ml')),
                                    DropdownMenuItem(
                                        value: 'L', child: Text('L')),
                                    DropdownMenuItem(
                                        value: 'ratio', child: Text('倍率')),
                                    DropdownMenuItem(
                                        value: 'ppm', child: Text('ppm')),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => d.unit = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 6),
              TextField(
                controller: _notesCtrl,
                decoration: const InputDecoration(labelText: '备注 (可选)'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: (_selectedPlantIds.isEmpty || _drafts.isEmpty)
              ? null
              : () async {
                  final water = double.tryParse(_waterCtrl.text.trim()) ?? 0;
                  if (!water.isFinite || water <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('请输入大于 0 的共享兑水量')),
                    );
                    return;
                  }
                  final items = <({
                    String inputType,
                    String inputId,
                    double amount,
                    String unit
                  })>[];
                  for (final d in _drafts) {
                    final amt = double.tryParse(d.amountCtrl.text.trim()) ?? 0;
                    if (d.inputId == null || !amt.isFinite || amt <= 0) {
                      continue;
                    }
                    items.add((
                      inputType: d.inputType,
                      inputId: d.inputId!,
                      amount: amt,
                      unit: d.unit,
                    ));
                  }
                  if (items.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('请至少填写一项有效的混配投入品与正数用量')),
                    );
                    return;
                  }
                  final count = await provider.recordTankMix(
                    plantIds: _selectedPlantIds.toList(),
                    items: items,
                    waterVolumeLiters: water,
                    appliedAt: _appliedAt,
                    notes: _notesCtrl.text.trim(),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..clearSnackBars()
                      ..showSnackBar(
                        SnackBar(content: Text('已批量生成 $count 条混配记录')),
                      );
                    Navigator.pop(context);
                  }
                },
          child: const Text('保存混配记录'),
        ),
      ],
    );
  }
}
