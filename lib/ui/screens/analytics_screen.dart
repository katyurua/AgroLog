import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/nutrient_elements.dart';
import '../../providers/agro_provider.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final summary = provider.currentNutrientSummary;
    final dateFmt = DateFormat('yyyy-MM-dd');

    final npkTotal = summary.nG + summary.p2o5G + summary.k2oG;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String?>(
                    value: provider.selectedAnalyticsPlantId,
                    decoration: const InputDecoration(
                      labelText: '统计作物 (默认最近施肥)',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('全部植物/作物'),
                      ),
                      ...provider.plants.map(
                        (p) => DropdownMenuItem<String?>(
                          value: p.id,
                          child: Text(p.name),
                        ),
                      ),
                    ],
                    onChanged: (val) => provider.setAnalyticsPlant(val),
                  ),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    '${dateFmt.format(provider.chartStartDate)} ~ ${dateFmt.format(provider.chartEndDate)}',
                  ),
                  onPressed: () async {
                    final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                      initialDateRange: DateTimeRange(
                        start: provider.chartStartDate,
                        end: provider.chartEndDate,
                      ),
                    );
                    if (range != null) {
                      await provider.setAnalyticsDateRange(
                          range.start, range.end);
                    }
                  },
                ),
                TextButton(
                  onPressed: () => provider.resetAnalyticsDateRangeToYtd(),
                  child: const Text('重置为今年至今'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _MetricCard(
              title: '肥料投入总量',
              value: '${summary.totalFertilizerG.toStringAsFixed(1)} g',
            ),
            _MetricCard(
              title: '纯氮 (N)',
              value: '${summary.nG.toStringAsFixed(2)} g',
              color: Colors.green,
            ),
            _MetricCard(
              title: '五氧化二磷 (P₂O₅) / 纯磷(P)',
              value:
                  '${summary.p2o5G.toStringAsFixed(2)} g / ${summary.pElementalG.toStringAsFixed(2)} g',
              color: Colors.orange,
            ),
            _MetricCard(
              title: '氧化钾 (K₂O) / 纯钾(K)',
              value:
                  '${summary.k2oG.toStringAsFixed(2)} g / ${summary.kElementalG.toStringAsFixed(2)} g',
              color: Colors.purple,
            ),
          ],
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 780;
            final barCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('NPK 实际用量柱状图 (g)',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 240,
                      child: BarChart(
                        BarChartData(
                          alignment: BarChartAlignment.spaceAround,
                          barTouchData: BarTouchData(enabled: true),
                          titlesData: FlTitlesData(
                            leftTitles: const AxisTitles(
                              sideTitles: SideTitles(
                                  showTitles: true, reservedSize: 44),
                            ),
                            topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false)),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (val, _) {
                                  const labels = ['N', 'P₂O₅', 'K₂O', '纯P', '纯K'];
                                  final idx = val.toInt();
                                  if (idx < 0 || idx >= labels.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(labels[idx],
                                        style: const TextStyle(fontSize: 12)),
                                  );
                                },
                              ),
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          barGroups: [
                            _bar(0, summary.nG, Colors.green),
                            _bar(1, summary.p2o5G, Colors.orange),
                            _bar(2, summary.k2oG, Colors.purple),
                            _bar(3, summary.pElementalG, Colors.deepOrangeAccent),
                            _bar(4, summary.kElementalG, Colors.deepPurpleAccent),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );

            final pieCard = Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('N - P₂O₅ - K₂O 比例饼图',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 240,
                      child: npkTotal <= 0
                          ? const Center(child: Text('所选范围内暂无大量元素施肥数据'))
                          : PieChart(
                              PieChartData(
                                sectionsSpace: 3,
                                centerSpaceRadius: 42,
                                sections: [
                                  PieChartSectionData(
                                    value: summary.nG,
                                    color: Colors.green,
                                    radius: 65,
                                    title:
                                        'N\n${(summary.nG / npkTotal * 100).toStringAsFixed(1)}%',
                                    titleStyle: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold),
                                  ),
                                  PieChartSectionData(
                                    value: summary.p2o5G,
                                    color: Colors.orange,
                                    radius: 65,
                                    title:
                                        'P₂O₅\n${(summary.p2o5G / npkTotal * 100).toStringAsFixed(1)}%',
                                    titleStyle: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold),
                                  ),
                                  PieChartSectionData(
                                    value: summary.k2oG,
                                    color: Colors.purple,
                                    radius: 65,
                                    title:
                                        'K₂O\n${(summary.k2oG / npkTotal * 100).toStringAsFixed(1)}%',
                                    titleStyle: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            );

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: barCard),
                  const SizedBox(width: 12),
                  Expanded(child: pieCard),
                ],
              );
            }
            return Column(
              children: [barCard, const SizedBox(height: 12), pieCard],
            );
          },
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('中微量元素累计施用量',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                if (summary.microElementsG.isEmpty)
                  const Text('所选范围内暂无中微量元素记录')
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: summary.microElementsG.entries.map((entry) {
                      final def = NutrientConstants.findBySymbol(entry.key);
                      final g = entry.value;
                      final display = g < 1.0
                          ? '${(g * 1000).toStringAsFixed(2)} mg'
                          : '${g.toStringAsFixed(3)} g';
                      return Chip(
                        label: Text(
                            '${def?.displayName ?? entry.key}: $display'),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  BarChartGroupData _bar(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: color,
          width: 22,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final Color? color;

  const _MetricCard({
    required this.title,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              Text(
                value,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
