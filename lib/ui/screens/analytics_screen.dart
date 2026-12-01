import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/nutrient_elements.dart';
import '../../providers/agro_provider.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String _mode = 'macro'; // 'macro' | 'micro'

  static const _nColor = Color(0xFF2E7D32);
  static const _pColor = Color(0xFFE65100);
  static const _kColor = Color(0xFF0277BD);
  static const _microColor = Color(0xFF00838F);

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final summary = provider.currentNutrientSummary;
    final dateFmt = DateFormat('yyyy-MM-dd');
    final cs = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: () => provider.syncNow(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'macro', label: Text('大量元素 (NPK)')),
                      ButtonSegment(value: 'micro', label: Text('中微量元素')),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => setState(() => _mode = s.first),
                  ),
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String?>(
                      value: provider.selectedAnalyticsPlantId,
                      decoration: const InputDecoration(
                        labelText: '统计作物',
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
                    icon: const Icon(Icons.date_range, size: 16),
                    label: Text(
                      '${dateFmt.format(provider.chartStartDate)} ~ ${dateFmt.format(provider.chartEndDate)}',
                      style: const TextStyle(fontSize: 12),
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
                    child: const Text('今年至今'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (_mode == 'macro')
            ..._buildMacroSection(context, provider, summary, cs)
          else
            ..._buildMicroSection(context, provider, summary, cs),
          const SizedBox(height: 12),
          _buildAnnualBoard(context, provider, cs),
        ],
      ),
    );
  }

  List<Widget> _buildMacroSection(
    BuildContext context,
    AgroProvider provider,
    dynamic summary,
    ColorScheme cs,
  ) {
    final npkTotal = summary.nG + summary.p2o5G + summary.k2oG;

    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _MetricCard(
            title: '大量元素肥总量',
            value: '${summary.macroFertilizerG.toStringAsFixed(1)} g',
            dotColor: cs.primary,
          ),
          _MetricCard(
            title: '纯氮 (N)',
            value: '${summary.nG.toStringAsFixed(2)} g',
            dotColor: _nColor,
          ),
          _MetricCard(
            title: '五氧化二磷 (P₂O₅)',
            value: '${summary.p2o5G.toStringAsFixed(2)} g',
            dotColor: _pColor,
          ),
          _MetricCard(
            title: '氧化钾 (K₂O)',
            value: '${summary.k2oG.toStringAsFixed(2)} g',
            dotColor: _kColor,
          ),
        ],
      ),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 780;
          final barCard = Card(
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
                        alignment: BarChartAlignment.spaceAround,
                        barTouchData: BarTouchData(enabled: true),
                        titlesData: FlTitlesData(
                          leftTitles: const AxisTitles(
                            sideTitles:
                                SideTitles(showTitles: true, reservedSize: 42),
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
                          _bar(0, summary.nG, _nColor),
                          _bar(1, summary.p2o5G, _pColor),
                          _bar(2, summary.k2oG, _kColor),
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
                                  color: _nColor,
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
                                  color: _pColor,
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
                                  color: _kColor,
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

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: barCard),
                const SizedBox(width: 10),
                Expanded(child: pieCard),
              ],
            );
          }
          return Column(
            children: [barCard, const SizedBox(height: 10), pieCard],
          );
        },
      ),
      const SizedBox(height: 10),
      _buildMonthlyTrendCard(
        context,
        provider,
        title: '大量元素月度用量合计趋势 (g)',
        isMicro: false,
      ),
    ];
  }

  List<Widget> _buildMicroSection(
    BuildContext context,
    AgroProvider provider,
    dynamic summary,
    ColorScheme cs,
  ) {
    final entries = summary.microElementsG.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _MetricCard(
            title: '中微量元素肥总量',
            value: '${summary.microFertilizerG.toStringAsFixed(2)} g',
            dotColor: _microColor,
          ),
          _MetricCard(
            title: '有效元素合计',
            value: '${summary.microElementsTotalG.toStringAsFixed(3)} g',
            dotColor: cs.primary,
          ),
          _MetricCard(
            title: '涉及元素种类',
            value: '${entries.length} 种',
            dotColor: _kColor,
          ),
        ],
      ),
      const SizedBox(height: 10),
      Card(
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
                      alignment: BarChartAlignment.spaceAround,
                      titlesData: FlTitlesData(
                        leftTitles: const AxisTitles(
                          sideTitles:
                              SideTitles(showTitles: true, reservedSize: 42),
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
                          _bar(i, entries[i].value, _microColor),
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
      ),
      const SizedBox(height: 10),
      _buildMonthlyTrendCard(
        context,
        provider,
        title: '中微量元素月度用量合计趋势 (g)',
        isMicro: true,
      ),
    ];
  }

  Widget _buildMonthlyTrendCard(
    BuildContext context,
    AgroProvider provider, {
    required String title,
    required bool isMicro,
  }) {
    final points = provider.monthlyTrend;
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
                        alignment: BarChartAlignment.spaceAround,
                        titlesData: FlTitlesData(
                          leftTitles: const AxisTitles(
                            sideTitles:
                                SideTitles(showTitles: true, reservedSize: 44),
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
                                      style: const TextStyle(fontSize: 11)),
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
                              isMicro ? _microColor : _nColor,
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

  Widget _buildAnnualBoard(
    BuildContext context,
    AgroProvider provider,
    ColorScheme cs,
  ) {
    final currentYear = DateTime.now().year;
    final years = List.generate(5, (i) => currentYear - i);
    final rows = provider.annualPlantTotals.where((r) {
      return _mode == 'micro'
          ? r.summary.microFertilizerG > 0
          : r.summary.macroFertilizerG > 0;
    }).toList();

    final maxVal = rows.isEmpty
        ? 1.0
        : rows
            .map((r) => _mode == 'micro'
                ? r.summary.microFertilizerG
                : r.summary.macroFertilizerG)
            .reduce((a, b) => a > b ? a : b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '${provider.annualBoardYear} 年度各植物${_mode == "micro" ? "中微量元素" : "大量元素"}用量看板',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const Spacer(),
                DropdownButton<int>(
                  value: provider.annualBoardYear,
                  isDense: true,
                  items: years
                      .map((y) =>
                          DropdownMenuItem(value: y, child: Text('$y 年')))
                      .toList(),
                  onChanged: (y) {
                    if (y != null) provider.setAnnualBoardYear(y);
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
                final val = _mode == 'micro'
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
                            _mode == 'micro'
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
                        color: _mode == 'micro' ? _microColor : _nColor,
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

  BarChartGroupData _bar(int x, double y, Color color) {
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: y,
          color: color,
          width: 20,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final Color dotColor;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 175,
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
