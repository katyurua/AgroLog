import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import '../widgets/analytics_charts.dart';
import '../widgets/confirm_delete_dialog.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  bool _showRawLogs = true;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final summary = provider.currentNutrientSummary;
    final dateFmt = DateFormat('yyyy-MM-dd');
    final cs = Theme.of(context).colorScheme;
    final plantMap = {for (final p in provider.plants) p.id: p.name};

    final safePlantId =
        provider.plants.any((p) => p.id == provider.selectedAnalyticsPlantId)
            ? provider.selectedAnalyticsPlantId
            : null;

    final mode = provider.analyticsMode;
    final microEntries = summary.microElementsG.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final rawLogs = provider.analyticsRawLogs;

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
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'macro', label: Text('大量元素 (NPK)')),
                      ButtonSegment(value: 'micro', label: Text('中微量元素')),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) => provider.setAnalyticsMode(s.first),
                  ),
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String?>(
                      value: safePlantId,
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
          if (mode == 'macro') ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MetricCard(
                  title: '大量元素肥总量',
                  value: '${summary.macroFertilizerG.toStringAsFixed(1)} g',
                  dotColor: cs.primary,
                ),
                MetricCard(
                  title: '纯氮 (N)',
                  value: '${summary.nG.toStringAsFixed(2)} g',
                  dotColor: AnalyticsColors.nColor,
                ),
                MetricCard(
                  title: '五氧化二磷 (P₂O₅)',
                  value: '${summary.p2o5G.toStringAsFixed(2)} g',
                  dotColor: AnalyticsColors.pColor,
                ),
                MetricCard(
                  title: '氧化钾 (K₂O)',
                  value: '${summary.k2oG.toStringAsFixed(2)} g',
                  dotColor: AnalyticsColors.kColor,
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 780) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: NpkBarChartCard(summary: summary)),
                      const SizedBox(width: 10),
                      Expanded(child: NpkPieChartCard(summary: summary)),
                    ],
                  );
                }
                return Column(
                  children: [
                    NpkBarChartCard(summary: summary),
                    const SizedBox(height: 10),
                    NpkPieChartCard(summary: summary),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            MonthlyTrendBarCard(
              title: '大量元素月度用量合计趋势 (g)',
              points: provider.monthlyTrend,
              isMicro: false,
            ),
          ] else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                MetricCard(
                  title: '中微量元素肥总量',
                  value: '${summary.microFertilizerG.toStringAsFixed(2)} g',
                  dotColor: AnalyticsColors.microColor,
                ),
                MetricCard(
                  title: '有效元素合计',
                  value: '${summary.microElementsTotalG.toStringAsFixed(3)} g',
                  dotColor: cs.primary,
                ),
                MetricCard(
                  title: '涉及元素种类',
                  value: '${microEntries.length} 种',
                  dotColor: AnalyticsColors.kColor,
                ),
              ],
            ),
            const SizedBox(height: 10),
            MicroElementsCard(entries: microEntries),
            const SizedBox(height: 10),
            MonthlyTrendBarCard(
              title: '中微量元素月度用量合计趋势 (g)',
              points: provider.monthlyTrend,
              isMicro: true,
            ),
          ],
          const SizedBox(height: 10),
          AnnualBoardCard(
            year: provider.annualBoardYear,
            isMicro: mode == 'micro',
            totals: provider.annualPlantTotals,
            onYearChanged: (y) => provider.setAnnualBoardYear(y),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('原始施肥与用药流水账 (${rawLogs.length})',
                          style: Theme.of(context).textTheme.titleSmall),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _showRawLogs = !_showRawLogs),
                        icon: Icon(
                            _showRawLogs
                                ? Icons.expand_less
                                : Icons.expand_more,
                            size: 18),
                        label: Text(_showRawLogs ? '收起' : '展开'),
                      ),
                    ],
                  ),
                  if (_showRawLogs) ...[
                    const Divider(height: 12),
                    if (rawLogs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          '所选作物与日期范围内暂无原始记录（全库共 ${provider.applicationLogs.length} 条记录，可尝试切换「全部植物」或点击「今年至今」）',
                        ),
                      )
                    else
                      ...rawLogs.map((log) {
                        final plantName =
                            plantMap[log.plantId] ?? '未知植物';
                        final typeLabel = switch (log.inputType) {
                          'macro_fertilizer' => '大量元素',
                          'micro_fertilizer' => '中微量',
                          'growth_regulator' => '调节剂',
                          _ => '农药',
                        };
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            log.isFertilizer
                                ? Icons.local_florist_outlined
                                : Icons.medication_outlined,
                            size: 18,
                          ),
                          title: Text(
                            '$plantName · ${log.inputNameSnapshot} [$typeLabel]',
                            style: const TextStyle(fontSize: 13),
                          ),
                          subtitle: Text(
                            '${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(log.appliedAt))} · '
                            '${log.amount} ${log.unit} (折算 ${log.resolvedMassGrams.toStringAsFixed(2)} g) · '
                            '${log.source == "check_in" ? "打卡" : "手动"}'
                            '${log.notes.isNotEmpty ? " · ${log.notes}" : ""}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, size: 17),
                            onPressed: () async {
                              if (await confirmDeleteDialog(context, title: '删除记录', content: '确认删除「${log.inputNameSnapshot}」的这条记录吗？')) {
                                await provider.deleteApplicationLog(log.id);
                              }
                            },
                          ),
                        );
                      }),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
