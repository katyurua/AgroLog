import 'package:flutter/material.dart';
import '../../core/utils/nutrient_calculator.dart';

/// 稀释倍率 / PPM 配比计算器独立弹窗组件（带完整 Controller 生命周期管理）
class DilutionCalculatorDialog extends StatefulWidget {
  const DilutionCalculatorDialog({super.key});

  @override
  State<DilutionCalculatorDialog> createState() =>
      _DilutionCalculatorDialogState();
}

class _DilutionCalculatorDialogState extends State<DilutionCalculatorDialog> {
  final _waterCtrl = TextEditingController(text: '15');
  final _valueCtrl = TextEditingController(text: '1000');
  String _mode = 'ratio';

  @override
  void dispose() {
    _waterCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final water = double.tryParse(_waterCtrl.text.trim()) ?? 0;
    final val = double.tryParse(_valueCtrl.text.trim()) ?? 0;

    final String resultText;
    if (_mode == 'ratio') {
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
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: const Text('稀释倍率 / PPM 配比计算器'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ratio', label: Text('按倍率计算')),
                ButtonSegment(value: 'ppm', label: Text('按 PPM 计算')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() {
                _mode = s.first;
                _valueCtrl.text = _mode == 'ratio' ? '1000' : '50';
              }),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _waterCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: '兑水量 (L 升)'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _valueCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _mode == 'ratio' ? '稀释倍率 (如 1000)' : '目标 ppm',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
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
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
