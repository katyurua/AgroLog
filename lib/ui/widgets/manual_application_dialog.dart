import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';

class ManualApplicationDialog extends StatefulWidget {
  final String? initialPlantId;
  const ManualApplicationDialog({super.key, this.initialPlantId});

  @override
  State<ManualApplicationDialog> createState() =>
      _ManualApplicationDialogState();
}

class _ManualApplicationDialogState extends State<ManualApplicationDialog> {
  String? _plantId;
  String _inputType = 'macro_fertilizer';
  String? _inputId;
  String _unit = 'g';
  DateTime _appliedAt = DateTime.now();

  final _amountCtrl = TextEditingController(text: '10');
  final _waterCtrl = TextEditingController(text: '10');
  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final p = context.read<AgroProvider>();
    _plantId = widget.initialPlantId ??
        (p.plants.isNotEmpty ? p.plants.first.id : null);
    _syncDefaultInput(p);
  }

  void _syncDefaultInput(AgroProvider p) {
    switch (_inputType) {
      case 'macro_fertilizer':
        _inputId = p.macroFertilizers.isNotEmpty
            ? p.macroFertilizers.first.id
            : null;
        _unit = 'g';
        break;
      case 'micro_fertilizer':
        _inputId = p.microFertilizers.isNotEmpty
            ? p.microFertilizers.first.id
            : null;
        _unit = 'g';
        break;
      case 'growth_regulator':
        if (p.growthRegulators.isNotEmpty) {
          final g = p.growthRegulators.first;
          _inputId = g.id;
          _unit = g.defaultDosageMode;
          _amountCtrl.text = g.defaultDosageValue.toString();
        } else {
          _inputId = null;
        }
        break;
      case 'pesticide':
        if (p.pesticides.isNotEmpty) {
          final pest = p.pesticides.first;
          _inputId = pest.id;
          _unit = pest.defaultDosageMode;
          _amountCtrl.text = pest.defaultDosageValue.toString();
        } else {
          _inputId = null;
        }
        break;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _waterCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final needsWater = _unit == 'ratio' || _unit == 'ppm';

    List<DropdownMenuItem<String>> inputItems = [];
    switch (_inputType) {
      case 'macro_fertilizer':
        inputItems = provider.macroFertilizers
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
        break;
      case 'micro_fertilizer':
        inputItems = provider.microFertilizers
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
        break;
      case 'growth_regulator':
        inputItems = provider.growthRegulators
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
        break;
      case 'pesticide':
        inputItems = provider.pesticides
            .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
            .toList();
        break;
    }

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: const Text('手动记录施肥 / 用药'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: _plantId,
                decoration: const InputDecoration(labelText: '目标植物/作物'),
                items: provider.plants
                    .map((p) =>
                        DropdownMenuItem(value: p.id, child: Text(p.name)))
                    .toList(),
                onChanged: (v) => setState(() => _plantId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _inputType,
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
                    _inputType = v;
                    _syncDefaultInput(provider);
                  });
                },
              ),
              const SizedBox(height: 12),
              if (inputItems.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('该分类下暂无投入品，请先在「肥药库」添加。',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                )
              else
                DropdownButtonFormField<String>(
                  value: _inputId,
                  decoration: const InputDecoration(labelText: '选择具体产品'),
                  items: inputItems,
                  onChanged: (v) => setState(() => _inputId = v),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _amountCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: _unit == 'ratio'
                            ? '稀释倍率 (如 1000)'
                            : _unit == 'ppm'
                                ? '浓度 (ppm)'
                                : '用量',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _unit,
                      decoration: const InputDecoration(labelText: '单位'),
                      items: const [
                        DropdownMenuItem(value: 'g', child: Text('g')),
                        DropdownMenuItem(value: 'kg', child: Text('kg')),
                        DropdownMenuItem(value: 'ml', child: Text('ml')),
                        DropdownMenuItem(value: 'L', child: Text('L')),
                        DropdownMenuItem(value: 'ratio', child: Text('倍率')),
                        DropdownMenuItem(value: 'ppm', child: Text('ppm')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _unit = v);
                      },
                    ),
                  ),
                ],
              ),
              if (needsWater) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _waterCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: '兑水量 (L 升)',
                    helperText: '用于精确折算实际投入品净重与 NPK 含量',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('施用日期 (支持补录)'),
                subtitle: Text(DateFormat('yyyy-MM-dd').format(_appliedAt)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _appliedAt,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now().add(const Duration(days: 1)),
                  );
                  if (picked != null) setState(() => _appliedAt = picked);
                },
              ),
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
          onPressed: (_plantId == null || _inputId == null)
              ? null
              : () async {
                  final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
                  final water = double.tryParse(_waterCtrl.text.trim());
                  if (!amount.isFinite || amount <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('请输入有效的正数用量')),
                    );
                    return;
                  }
                  if (needsWater &&
                      (water == null || !water.isFinite || water <= 0)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('按倍率或 ppm 记录时，请输入大于 0 的兑水量')),
                    );
                    return;
                  }
                  await provider.recordApplication(
                    plantId: _plantId!,
                    inputType: _inputType,
                    inputId: _inputId!,
                    amount: amount,
                    unit: _unit,
                    waterVolumeLiters: needsWater ? water : null,
                    appliedAt: _appliedAt,
                    source: 'manual',
                    notes: _notesCtrl.text.trim(),
                  );
                  if (context.mounted) Navigator.pop(context);
                },
          child: const Text('保存记录'),
        ),
      ],
    );
  }
}
