import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/nutrient_elements.dart';
import '../../core/utils/nutrient_calculator.dart';
import '../../data/models/growth_regulator.dart';
import '../../data/models/macro_fertilizer.dart';
import '../../data/models/micro_fertilizer.dart';
import '../../data/models/pesticide.dart';
import '../../providers/agro_provider.dart';
import '../widgets/confirm_delete_dialog.dart';

class InputsScreen extends StatefulWidget {
  final int initialTab;
  final bool showAppBar;
  const InputsScreen({super.key, this.initialTab = 0, this.showAppBar = true});

  static Future<void> showDilutionCalculator(BuildContext context) =>
      _InputsScreenState._showDilutionCalculator(context);

  @override
  State<InputsScreen> createState() => _InputsScreenState();
}

class _InputsScreenState extends State<InputsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this, initialIndex: widget.initialTab);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();

    if (!widget.showAppBar) {
      return Scaffold(
        body: switch (widget.initialTab) {
          0 => _buildMacroList(context, provider),
          1 => _buildMicroList(context, provider),
          2 => _buildRegulatorList(context, provider),
          _ => _buildPesticideList(context, provider),
        },
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            switch (widget.initialTab) {
              case 0: _showMacroDialog(context); break;
              case 1: _showMicroDialog(context); break;
              case 2: _showRegulatorDialog(context); break;
              case 3: _showPesticideDialog(context); break;
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('新增投入品'),
        ),
      );
    }
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: _tabCtrl,
                  isScrollable: true,
                  tabs: const [
                    Tab(text: '大量元素肥料'),
                    Tab(text: '中微量元素肥'),
                    Tab(text: '生长调节剂'),
                    Tab(text: '农药管理'),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => _showDilutionCalculator(context),
                icon: const Icon(Icons.calculate_outlined, size: 18),
                label: const Text('配比计算器'),
              ),
              const SizedBox(width: 8),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildMacroList(context, provider),
          _buildMicroList(context, provider),
          _buildRegulatorList(context, provider),
          _buildPesticideList(context, provider),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          switch (_tabCtrl.index) {
            case 0:
              _showMacroDialog(context);
              break;
            case 1:
              _showMicroDialog(context);
              break;
            case 2:
              _showRegulatorDialog(context);
              break;
            case 3:
              _showPesticideDialog(context);
              break;
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('新增投入品'),
      ),
    );
  }

  Widget _buildMacroList(BuildContext context, AgroProvider provider) {
    if (provider.macroFertilizers.isEmpty) {
      return const Center(child: Text('暂无大量元素肥料，点击右下角添加'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: provider.macroFertilizers.length,
      itemBuilder: (_, i) {
        final f = provider.macroFertilizers[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text('${f.name} (${f.npkLabel})'),
            subtitle: Text(
              '${f.brand.isNotEmpty ? "${f.brand} · " : ""}剂型: ${f.form} · 比重: ${f.densityGPerMl} g/ml'
              '${f.ecReference != null ? " · EC: ${f.ecReference}" : ""}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _showMacroDialog(context, existing: f),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDeleteDialog(context, title: '删除肥料', content: '确认删除「${f.name}」吗？')) {
                      await provider.deleteMacroFertilizer(f.id);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMicroList(BuildContext context, AgroProvider provider) {
    if (provider.microFertilizers.isEmpty) {
      return const Center(child: Text('暂无中微量元素肥料，点击右下角添加'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: provider.microFertilizers.length,
      itemBuilder: (_, i) {
        final f = provider.microFertilizers[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(f.name),
            subtitle: Text('${f.elementsSummary} · ${f.form}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _showMicroDialog(context, existing: f),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDeleteDialog(context, title: '删除中微量元素肥', content: '确认删除「${f.name}」吗？')) {
                      await provider.deleteMicroFertilizer(f.id);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRegulatorList(BuildContext context, AgroProvider provider) {
    if (provider.growthRegulators.isEmpty) {
      return const Center(child: Text('暂无生长调节剂，点击右下角添加'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: provider.growthRegulators.length,
      itemBuilder: (_, i) {
        final g = provider.growthRegulators[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(g.name),
            subtitle: Text(
              '默认: ${g.defaultDosageLabel} · 安全间隔: ${g.safetyIntervalDays}天 · 使用间隔: ${g.usageIntervalDays}天',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _showRegulatorDialog(context, existing: g),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDeleteDialog(context, title: '删除生长调节剂', content: '确认删除「${g.name}」吗？')) {
                      await provider.deleteGrowthRegulator(g.id);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPesticideList(BuildContext context, AgroProvider provider) {
    if (provider.pesticides.isEmpty) {
      return const Center(child: Text('暂无农药，点击右下角添加'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: provider.pesticides.length,
      itemBuilder: (_, i) {
        final p = provider.pesticides[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(p.name),
            subtitle: Text(
              '默认: ${p.defaultDosageLabel} · 安全间隔: ${p.safetyIntervalDays}天 · 使用间隔: ${p.usageIntervalDays}天'
              '${p.resistanceGroup.isNotEmpty ? " · 抗性组: ${p.resistanceGroup}" : ""}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _showPesticideDialog(context, existing: p),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDeleteDialog(context, title: '删除农药', content: '确认删除「${p.name}」吗？')) {
                      await provider.deletePesticide(p.id);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showMacroDialog(BuildContext context,
      {MacroFertilizer? existing}) async {
    final provider = context.read<AgroProvider>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final brandCtrl = TextEditingController(text: existing?.brand ?? '');
    final nCtrl =
        TextEditingController(text: (existing?.nPercent ?? 20).toString());
    final pCtrl =
        TextEditingController(text: (existing?.p2o5Percent ?? 20).toString());
    final kCtrl =
        TextEditingController(text: (existing?.k2oPercent ?? 20).toString());
    final densityCtrl =
        TextEditingController(text: (existing?.densityGPerMl ?? 1.0).toString());
    final ecCtrl =
        TextEditingController(text: existing?.ecReference?.toString() ?? '');
    final priceCtrl =
        TextEditingController(text: existing?.pricePerKg?.toString() ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String form = existing?.form ?? 'water_soluble';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? '新增大量元素肥料' : '编辑大量元素肥料'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: '肥料名称 *')),
                  TextField(
                      controller: brandCtrl,
                      decoration: const InputDecoration(labelText: '品牌 / 厂家')),
                  DropdownButtonFormField<String>(
                    value: form,
                    decoration: const InputDecoration(labelText: '剂型'),
                    items: const [
                      DropdownMenuItem(
                          value: 'water_soluble', child: Text('水溶肥')),
                      DropdownMenuItem(
                          value: 'granular', child: Text('颗粒复合肥')),
                      DropdownMenuItem(value: 'liquid', child: Text('液体肥')),
                      DropdownMenuItem(
                          value: 'slow_release', child: Text('缓释肥/控释肥')),
                      DropdownMenuItem(value: 'organic', child: Text('有机肥')),
                    ],
                    onChanged: (v) => setState(() => form = v ?? form),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(labelText: 'N %'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'P₂O₅ %'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: kCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: 'K₂O %'),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: densityCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: '比重 (g/ml)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: ecCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: '1g/L EC值'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: '单价 (元/kg)'),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                      controller: notesCtrl,
                      decoration: const InputDecoration(labelText: '备注')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final now = provider.repo.nowMs();
                await provider.saveMacroFertilizer(MacroFertilizer(
                  id: existing?.id ?? provider.repo.newId(),
                  name: name,
                  brand: brandCtrl.text.trim(),
                  form: form,
                  nPercent: double.tryParse(nCtrl.text.trim()) ?? 0,
                  p2o5Percent: double.tryParse(pCtrl.text.trim()) ?? 0,
                  k2oPercent: double.tryParse(kCtrl.text.trim()) ?? 0,
                  densityGPerMl:
                      double.tryParse(densityCtrl.text.trim()) ?? 1.0,
                  ecReference: double.tryParse(ecCtrl.text.trim()),
                  pricePerKg: double.tryParse(priceCtrl.text.trim()),
                  notes: notesCtrl.text.trim(),
                  createdAt: existing?.createdAt ?? now,
                  updatedAt: now,
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMicroDialog(BuildContext context,
      {MicroFertilizer? existing}) async {
    final provider = context.read<AgroProvider>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final brandCtrl = TextEditingController(text: existing?.brand ?? '');
    final densityCtrl =
        TextEditingController(text: (existing?.densityGPerMl ?? 1.0).toString());
    final nCtrl =
        TextEditingController(text: (existing?.nPercent ?? 0.0).toString());
    final pCtrl =
        TextEditingController(text: (existing?.p2o5Percent ?? 0.0).toString());
    final kCtrl =
        TextEditingController(text: (existing?.k2oPercent ?? 0.0).toString());
    String form = existing?.form ?? 'chelate_edta';

    final selectedElements =
        Map<String, double>.from(existing?.elementPercents ?? {});
    final elemCtrls = <String, TextEditingController>{
      for (final e in selectedElements.entries)
        e.key: TextEditingController(text: e.value.toString()),
    };

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? '新增中微量元素肥料' : '编辑中微量元素肥料'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: '肥料名称 *')),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                            controller: brandCtrl,
                            decoration: const InputDecoration(labelText: '品牌')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: densityCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration:
                              const InputDecoration(labelText: '比重 (g/ml)'),
                        ),
                      ),
                    ],
                  ),
                  DropdownButtonFormField<String>(
                    value: form,
                    decoration: const InputDecoration(labelText: '螯合/剂型'),
                    items: const [
                      DropdownMenuItem(
                          value: 'chelate_edta', child: Text('EDTA 螯合')),
                      DropdownMenuItem(
                          value: 'chelate_eddha', child: Text('EDDHA 螯合')),
                      DropdownMenuItem(value: 'sulfate', child: Text('硫酸盐/无机')),
                      DropdownMenuItem(value: 'liquid', child: Text('糖醇/液体')),
                      DropdownMenuItem(value: 'granular', child: Text('颗粒')),
                    ],
                    onChanged: (v) => setState(() => form = v ?? form),
                  ),
                  const SizedBox(height: 10),
                  const Text('附带氮磷钾含量 (%)（可选，如硝酸钙含氮）：',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: nCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'N %', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: pCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'P₂O₅ %', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: kCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'K₂O %', isDense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('点选内置中微量元素并填写有效含量 (%)：',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: NutrientConstants.builtInMicroElements.map((el) {
                      final isSelected = selectedElements.containsKey(el.symbol);
                      return FilterChip(
                        label: Text(el.displayName),
                        selected: isSelected,
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              selectedElements[el.symbol] = 1.0;
                              elemCtrls[el.symbol] =
                                  TextEditingController(text: '1.0');
                            } else {
                              selectedElements.remove(el.symbol);
                              elemCtrls.remove(el.symbol)?.dispose();
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  ...selectedElements.keys.map((symbol) {
                    final def = NutrientConstants.findBySymbol(symbol);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 90,
                            child: Text(def?.displayName ?? symbol),
                          ),
                          Expanded(
                            child: TextField(
                              controller: elemCtrls[symbol],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: '含量 (%)',
                                isDense: true,
                              ),
                              onChanged: (val) {
                                selectedElements[symbol] =
                                    double.tryParse(val) ?? 0;
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty || selectedElements.isEmpty) return;
                final finalMap = <String, double>{};
                for (final k in selectedElements.keys) {
                  finalMap[k] =
                      double.tryParse(elemCtrls[k]?.text.trim() ?? '') ?? 0;
                }
                final now = provider.repo.nowMs();
                await provider.saveMicroFertilizer(MicroFertilizer(
                  id: existing?.id ?? provider.repo.newId(),
                  name: name,
                  brand: brandCtrl.text.trim(),
                  form: form,
                  nPercent: double.tryParse(nCtrl.text.trim()) ?? 0.0,
                  p2o5Percent: double.tryParse(pCtrl.text.trim()) ?? 0.0,
                  k2oPercent: double.tryParse(kCtrl.text.trim()) ?? 0.0,
                  elementPercents: finalMap,
                  densityGPerMl:
                      double.tryParse(densityCtrl.text.trim()) ?? 1.0,
                  createdAt: existing?.createdAt ?? now,
                  updatedAt: now,
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRegulatorDialog(BuildContext context,
      {GrowthRegulator? existing}) async {
    final provider = context.read<AgroProvider>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final aiCtrl =
        TextEditingController(text: existing?.activeIngredient ?? '');
    final valCtrl = TextEditingController(
        text: (existing?.defaultDosageValue ?? 50).toString());
    final phiCtrl = TextEditingController(
        text: (existing?.safetyIntervalDays ?? 7).toString());
    final intervalCtrl = TextEditingController(
        text: (existing?.usageIntervalDays ?? 14).toString());
    String mode = existing?.defaultDosageMode ?? 'ppm';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? '新增生长调节剂' : '编辑生长调节剂'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: '名称 *')),
                  TextField(
                      controller: aiCtrl,
                      decoration: const InputDecoration(labelText: '有效成分')),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: mode,
                          decoration: const InputDecoration(labelText: '默认方式'),
                          items: const [
                            DropdownMenuItem(value: 'ppm', child: Text('ppm')),
                            DropdownMenuItem(
                                value: 'ratio', child: Text('稀释倍率')),
                          ],
                          onChanged: (v) => setState(() => mode = v ?? 'ppm'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: valCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: mode == 'ppm' ? '默认 ppm' : '默认倍率',
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: phiCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: '安全间隔期 (天)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: intervalCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: '使用间隔 (天)'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final now = provider.repo.nowMs();
                await provider.saveGrowthRegulator(GrowthRegulator(
                  id: existing?.id ?? provider.repo.newId(),
                  name: name,
                  activeIngredient: aiCtrl.text.trim(),
                  defaultDosageMode: mode,
                  defaultDosageValue:
                      double.tryParse(valCtrl.text.trim()) ?? 50,
                  safetyIntervalDays: int.tryParse(phiCtrl.text.trim()) ?? 7,
                  usageIntervalDays:
                      int.tryParse(intervalCtrl.text.trim()) ?? 14,
                  createdAt: existing?.createdAt ?? now,
                  updatedAt: now,
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPesticideDialog(BuildContext context,
      {Pesticide? existing}) async {
    final provider = context.read<AgroProvider>();
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final aiCtrl =
        TextEditingController(text: existing?.activeIngredient ?? '');
    final targetCtrl = TextEditingController(text: existing?.targetPests ?? '');
    final resCtrl =
        TextEditingController(text: existing?.resistanceGroup ?? '');
    final valCtrl = TextEditingController(
        text: (existing?.defaultDosageValue ?? 1000).toString());
    final phiCtrl = TextEditingController(
        text: (existing?.safetyIntervalDays ?? 7).toString());
    final intervalCtrl = TextEditingController(
        text: (existing?.usageIntervalDays ?? 7).toString());
    String mode = existing?.defaultDosageMode ?? 'ratio';
    String category = existing?.category ?? 'insecticide';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? '新增农药' : '编辑农药'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: '农药名称 *')),
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: '分类'),
                    items: const [
                      DropdownMenuItem(
                          value: 'insecticide', child: Text('杀虫剂')),
                      DropdownMenuItem(value: 'fungicide', child: Text('杀菌剂')),
                      DropdownMenuItem(value: 'acaricide', child: Text('杀螨剂')),
                      DropdownMenuItem(value: 'herbicide', child: Text('除草剂')),
                      DropdownMenuItem(
                          value: 'biological', child: Text('生物农药')),
                    ],
                    onChanged: (v) => setState(() => category = v ?? category),
                  ),
                  TextField(
                      controller: aiCtrl,
                      decoration: const InputDecoration(labelText: '有效成分')),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                            controller: targetCtrl,
                            decoration:
                                const InputDecoration(labelText: '防治对象')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                            controller: resCtrl,
                            decoration: const InputDecoration(
                                labelText: '抗性组 (IRAC/FRAC)')),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: mode,
                          decoration: const InputDecoration(labelText: '默认方式'),
                          items: const [
                            DropdownMenuItem(
                                value: 'ratio', child: Text('稀释倍率')),
                            DropdownMenuItem(value: 'ppm', child: Text('ppm')),
                          ],
                          onChanged: (v) =>
                              setState(() => mode = v ?? 'ratio'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: valCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: mode == 'ppm' ? '默认 ppm' : '默认倍率',
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: phiCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: '安全间隔期 (天)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: intervalCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: '施药间隔 (天)'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final now = provider.repo.nowMs();
                await provider.savePesticide(Pesticide(
                  id: existing?.id ?? provider.repo.newId(),
                  name: name,
                  category: category,
                  activeIngredient: aiCtrl.text.trim(),
                  targetPests: targetCtrl.text.trim(),
                  resistanceGroup: resCtrl.text.trim(),
                  defaultDosageMode: mode,
                  defaultDosageValue:
                      double.tryParse(valCtrl.text.trim()) ?? 1000,
                  safetyIntervalDays: int.tryParse(phiCtrl.text.trim()) ?? 7,
                  usageIntervalDays:
                      int.tryParse(intervalCtrl.text.trim()) ?? 7,
                  createdAt: existing?.createdAt ?? now,
                  updatedAt: now,
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  static Future<void> _showDilutionCalculator(BuildContext context) async {
    final waterCtrl = TextEditingController(text: '15');
    final valueCtrl = TextEditingController(text: '1000');
    String mode = 'ratio';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final water = double.tryParse(waterCtrl.text) ?? 0;
          final val = double.tryParse(valueCtrl.text) ?? 0;
          String resultText = '';
          if (mode == 'ratio') {
            final res = NutrientCalculator.fromDilutionRatio(
              waterLiters: water,
              dilutionRatio: val,
            );
            resultText =
                '需药/肥量: ${res.productMlOrG.toStringAsFixed(2)} ml (或按比重折算 g)\n等效浓度: ${res.approxPpm.toStringAsFixed(1)} ppm';
          } else {
            final res = NutrientCalculator.fromTargetPpm(
              waterLiters: water,
              targetPpm: val,
            );
            resultText =
                '需药/肥量: ${res.productGrams.toStringAsFixed(3)} g (或按比重折算 ml)\n等效倍率: 1:${res.equivalentRatio.toStringAsFixed(0)} 倍';
          }

          return AlertDialog(
            title: const Text('稀释倍率 / PPM 配比计算器'),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'ratio', label: Text('按倍率计算')),
                      ButtonSegment(value: 'ppm', label: Text('按 PPM 计算')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => setState(() {
                      mode = s.first;
                      valueCtrl.text = mode == 'ratio' ? '1000' : '50';
                    }),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: waterCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: '兑水量 (L 升)'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: valueCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: mode == 'ratio' ? '稀释倍率 (如 1000)' : '目标 ppm',
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(ctx).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(resultText,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
            ],
          );
        },
      ),
    );
  }
}
