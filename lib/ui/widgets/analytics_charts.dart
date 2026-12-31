import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../core/constants/nutrient_elements.dart';
import '../../core/utils/nutrient_calculator.dart';
import '../../data/repositories/agro_repository.dart';

class AnalyticsColors {
  static const nColor = Color(0xFF2E7D32);
  static const pColor = Color(0xFFE65100);
  static const kColor = Color(0xFF0277BD);
  static const microColor = Color(0xFF00838F);
}

class MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final Color dotColor;
  final double? width;

  const MetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.dotColor,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: dotColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NpkBarChartCard extends StatelessWidget {
  final NutrientSummary summary;
  const NpkBarChartCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final maxVal = [summary.nG, summary.p2o5G, summary.k2oG]
        .reduce((a, b) => a > b ? a : b);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('NPK 实际用量柱状图 (g)',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 210,
              child: BarChart(
                BarChartData(
                  minY: 0,
                  maxY: maxVal <= 0 ? 10.0 : maxVal * 1.2,
                  alignment: BarChartAlignment.spaceAround,
                  barTouchData: _monoTouchData(context),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles:
                          SideTitles(
                        showTitles: true,
                        reservedSize: 44,
                        getTitlesWidget: (v, meta) => Text(
                          meta.formattedValue,
                          style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface),
                        ),
                      ),
                    ),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (val, _) {
                          const labels = ['N', 'P₂O₅', 'K₂O'];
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
                    _bar(0, summary.nG, AnalyticsColors.nColor),
                    _bar(1, summary.p2o5G, AnalyticsColors.pColor),
                    _bar(2, summary.k2oG, AnalyticsColors.kColor),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NpkPieChartCard extends StatelessWidget {
  final NutrientSummary summary;
  const NpkPieChartCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final npkTotal = summary.nG + summary.p2o5G + summary.k2oG;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('N - P₂O₅ - K₂O 比例饼图',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 210,
              child: npkTotal <= 0
                  ? const Center(child: Text('所选范围内暂无大量元素施肥数据'))
                  : PieChart(
                      PieChartData(
                        sectionsSpace: 3,
                        centerSpaceRadius: 36,
                        sections: [
                          PieChartSectionData(
                            value: summary.nG,
                            color: AnalyticsColors.nColor,
                            radius: 60,
                            title:
                                'N\n${(summary.nG / npkTotal * 100).toStringAsFixed(1)}%',
                            titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                          ),
                          PieChartSectionData(
                            value: summary.p2o5G,
                            color: AnalyticsColors.pColor,
                            radius: 60,
                            title:
                                'P₂O₅\n${(summary.p2o5G / npkTotal * 100).toStringAsFixed(1)}%',
                            titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                          ),
                          PieChartSectionData(
                            value: summary.k2oG,
                            color: AnalyticsColors.kColor,
                            radius: 60,
                            title:
                                'K₂O\n${(summary.k2oG / npkTotal * 100).toStringAsFixed(1)}%',
                            titleStyle: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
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
  }
}

class MicroElementsCard extends StatelessWidget {
  final List<MapEntry<String, double>> entries;
  const MicroElementsCard({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final maxVal = entries.isEmpty ? 0.0 : entries.first.value;
    final barWidth = entries.length > 8 ? 12.0 : 20.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('中微量元素实际用量明细',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              const Text('所选范围内暂无中微量元素施肥记录')
            else ...[
              SizedBox(
                height: 200,
                child: BarChart(
                  BarChartData(
                    minY: 0,
                    maxY: maxVal <= 0 ? 1.0 : maxVal * 1.2,
                    alignment: BarChartAlignment.spaceAround,
                    barTouchData: _monoTouchData(context),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(
                        sideTitles:
                            SideTitles(
                        showTitles: true,
                        reservedSize: 44,
                        getTitlesWidget: (v, meta) => Text(
                          meta.formattedValue,
                          style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface),
                        ),
                      ),
                      ),
                      topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (val, _) {
                            final idx = val.toInt();
                            if (idx < 0 || idx >= entries.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(entries[idx].key,
                                  style: const TextStyle(fontSize: 11)),
                            );
                          },
                        ),
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    barGroups: [
                      for (int i = 0; i < entries.length; i++)
                        _bar(i, entries[i].value, AnalyticsColors.microColor,
                            width: barWidth),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: entries.map((entry) {
                  final def = NutrientConstants.findBySymbol(entry.key);
                  final g = entry.value;
                  final display = g < 1.0
                      ? '${(g * 1000).toStringAsFixed(2)} mg'
                      : '${g.toStringAsFixed(3)} g';
                  return Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text('${def?.displayName ?? entry.key}: $display',
                        style: const TextStyle(fontSize: 12)),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class MonthlyTrendBarCard extends StatelessWidget {
  final String title;
  final List<MonthlyNutrientPoint> points;
  final bool isMicro;

  const MonthlyTrendBarCard({
    super.key,
    required this.title,
    required this.points,
    required this.isMicro,
  });

  @override
  Widget build(BuildContext context) {
    final maxVal = points
        .map((p) =>
            isMicro ? p.summary.microFertilizerG : p.summary.macroFertilizerG)
        .fold(0.0, (a, b) => a > b ? a : b);
    final barWidth = points.length > 12 ? 10.0 : 18.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: points.isEmpty
                  ? const Center(child: Text('暂无月度趋势数据'))
                  : BarChart(
                      BarChartData(
                        minY: 0,
                        maxY: maxVal <= 0 ? 10.0 : maxVal * 1.2,
                        alignment: BarChartAlignment.spaceAround,
                        barTouchData: _monoTouchData(context),
                        titlesData: FlTitlesData(
                          leftTitles: AxisTitles(
                            sideTitles:
                                SideTitles(
                                showTitles: true,
                                reservedSize: 44,
                                getTitlesWidget: (v, meta) => Text(
                                  meta.formattedValue,
                                  style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface),
                                ),
                              ),
                          ),
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (val, _) {
                                final idx = val.toInt();
                                if (idx < 0 || idx >= points.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(points[idx].label,
                                      style: const TextStyle(fontSize: 10)),
                                );
                              },
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        barGroups: [
                          for (int i = 0; i < points.length; i++)
                            _bar(
                              i,
                              isMicro
                                  ? points[i].summary.microFertilizerG
                                  : points[i].summary.macroFertilizerG,
                              isMicro
                                  ? AnalyticsColors.microColor
                                  : AnalyticsColors.nColor,
                              width: barWidth,
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class AnnualBoardCard extends StatelessWidget {
  final int year;
  final bool isMicro;
  final List<AnnualPlantTotal> totals;
  final ValueChanged<int> onYearChanged;

  const AnnualBoardCard({
    super.key,
    required this.year,
    required this.isMicro,
    required this.totals,
    required this.onYearChanged,
  });

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final years = List.generate(5, (i) => currentYear - i);
    final rows = totals.where((r) {
      return isMicro
          ? r.summary.microFertilizerG > 0
          : r.summary.macroFertilizerG > 0;
    }).toList();

    final maxVal = rows.isEmpty
        ? 1.0
        : rows
            .map((r) =>
                isMicro ? r.summary.microFertilizerG : r.summary.macroFertilizerG)
            .reduce((a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$year 年度各植物${isMicro ? "中微量元素" : "大量元素"}用量看板',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                DropdownButton<int>(
                  value: years.contains(year) ? year : years.first,
                  isDense: true,
                  items: years
                      .map((y) =>
                          DropdownMenuItem(value: y, child: Text('$y 年')))
                      .toList(),
                  onChanged: (y) {
                    if (y != null) onYearChanged(y);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('该年度暂无施肥记录'),
              )
            else
              ...rows.map((row) {
                final val = isMicro
                    ? row.summary.microFertilizerG
                    : row.summary.macroFertilizerG;
                final ratio = maxVal > 0 ? (val / maxVal).clamp(0.0, 1.0) : 0.0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(row.plantName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                          ),
                          Text(
                            isMicro
                                ? '肥 ${val.toStringAsFixed(2)} g (有效元素 ${row.summary.microElementsTotalG.toStringAsFixed(2)} g)'
                                : '肥 ${val.toStringAsFixed(1)} g · N ${row.summary.nG.toStringAsFixed(1)} / P₂O₅ ${row.summary.p2o5G.toStringAsFixed(1)} / K₂O ${row.summary.k2oG.toStringAsFixed(1)} g',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(4),
                        color: isMicro
                            ? AnalyticsColors.microColor
                            : AnalyticsColors.nColor,
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

BarTouchData _monoTouchData(BuildContext context) {
  return BarTouchData(
    enabled: true,
    touchTooltipData: BarTouchTooltipData(
      getTooltipColor: (_) => Colors.black87,
      getTooltipItem: (group, groupIndex, rod, rodIndex) {
        return BarTooltipItem(
          rod.toY.toStringAsFixed(2),
          const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        );
      },
    ),
  );
}

BarChartGroupData _bar(int x, double y, Color color, {double width = 20}) {
  return BarChartGroupData(
    x: x,
    barRods: [
      BarChartRodData(
        toY: y,
        color: color,
        width: width,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      ),
    ],
  );
}
