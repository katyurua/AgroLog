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
  int _rawPage = 0;

  void _showPlantPickerSheet(BuildContext context, AgroProvider provider) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final selectedId = provider.selectedAnalyticsPlantId;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    '选择统计对象',
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.grass_outlined),
                        title: const Text('全部植物'),
                        trailing: selectedId == null
                            ? const Icon(Icons.check_circle)
                            : null,
                        onTap: () {
                          Navigator.pop(ctx);
                          provider.setAnalyticsTabKey('');
                        },
                      ),
                      ...provider.plants.map((p) {
                        final isSelected = selectedId == p.id;
                        return ListTile(
                          leading: const Icon(Icons.eco_outlined),
                          title: Text(p.name),
                          subtitle: p.location.isNotEmpty
                              ? Text(p.location)
                              : null,
                          trailing: isSelected
                              ? const Icon(Icons.check_circle)
                              : null,
                          onTap: () {
                            Navigator.pop(ctx);
                            provider.setAnalyticsTabKey(p.id);
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final dateFmt = DateFormat('yyyy-MM-dd');
    final isLedger = provider.analyticsTabKey == '__ledger__';

    String currentPlantLabel = '全部植物';
    if (provider.selectedAnalyticsPlantId != null) {
      for (final p in provider.plants) {
        if (p.id == provider.selectedAnalyticsPlantId) {
          currentPlantLabel = p.name;
          break;
        }
      }
    }

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: 'stats',
                        icon: Icon(Icons.bar_chart_outlined, size: 18),
                        label: Text('养分统计'),
                      ),
                      ButtonSegment(
                        value: 'ledger',
                        icon: Icon(Icons.receipt_long_outlined, size: 18),
                        label: Text('流水账与年度'),
                      ),
                    ],
                    selected: {isLedger ? 'ledger' : 'stats'},
                    onSelectionChanged: (s) {
                      if (s.first == 'ledger') {
                        provider.setAnalyticsTabKey('__ledger__');
                      } else {
                        provider.setAnalyticsTabKey(
                          provider.selectedAnalyticsPlantId ?? '',
                        );
                      }
                    },
                  ),
                ),
                if (!isLedger) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () => _showPlantPickerSheet(context, provider),
                      icon: const Icon(Icons.eco_outlined, size: 18),
                      label: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '当前对象：$currentPlantLabel',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.keyboard_arrow_down, size: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: isLedger
                ? _buildLedgerAndAnnualTab(context, provider, dateFmt)
                : _buildPlantStatsTab(context, provider, dateFmt),
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerAndAnnualTab(
    BuildContext context,
    AgroProvider provider,
    DateFormat dateFmt,
  ) {
    final plantMap = {for (final p in provider.plants) p.id: p.name};
    final rawLogs = provider.analyticsRawLogs;
    final pageSize = provider.analyticsPageSize;
    final totalPages =
        rawLogs.isEmpty ? 1 : ((rawLogs.length - 1) ~/ pageSize) + 1;
    final currentPage = _rawPage.clamp(0, totalPages - 1);
    final startIdx = currentPage * pageSize;
    final endIdx = (startIdx + pageSize).clamp(0, rawLogs.length);
    final pageItems =
        rawLogs.isEmpty ? const [] : rawLogs.sublist(startIdx, endIdx);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: () => provider.syncNow(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10),
        children: [
          _buildDateRangeCard(context, provider, dateFmt, showModeToggle: false),
          const SizedBox(height: 10),
          AnnualBoardCard(
            year: provider.annualBoardYear,
            isMicro: provider.analyticsMode == 'micro',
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('原始施肥与用药流水账 (${rawLogs.length})',
                          style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(width: 8),
                      DropdownButton<int>(
                        value: pageSize,
                        items: const [
                          DropdownMenuItem(value: 10, child: Text('每页 10 条')),
                          DropdownMenuItem(value: 25, child: Text('每页 25 条')),
                          DropdownMenuItem(value: 50, child: Text('每页 50 条')),
                          DropdownMenuItem(value: 100, child: Text('每页 100 条')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _rawPage = 0);
                            provider.setAnalyticsPageSize(v);
                          }
                        },
                      ),
                    ],
                  ),
                  const Divider(height: 12),
                  if (rawLogs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        '所选日期范围内暂无原始记录（全库共 ${provider.applicationLogs.length} 条记录，可点击「今年至今」）',
                      ),
                    )
                  else ...[
                    for (int i = 0; i < pageItems.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _buildRawLogTile(
                        context,
                        provider,
                        pageItems[i],
                        plantMap,
                        dateFmt,
                        isDark,
                      ),
                    ],
                    if (totalPages > 1) ...[
                      const Divider(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '第 ${currentPage + 1} / $totalPages 页',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: currentPage > 0
                                ? () => setState(() => _rawPage = currentPage - 1)
                                : null,
                            child: const Text('上一页'),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            onPressed: currentPage < totalPages - 1
                                ? () => setState(() => _rawPage = currentPage + 1)
                                : null,
                            child: const Text('下一页'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRawLogTile(
    BuildContext context,
    AgroProvider provider,
    dynamic log,
    Map<String, String> plantMap,
    DateFormat dateFmt,
    bool isDark,
  ) {
    final plantName = plantMap[log.plantId] ?? '未知植物';
    final (String typeLabel, Color badgeBg) = switch (log.inputType) {
      'macro_fertilizer' => (
          '大量元素',
          isDark ? const Color(0xFF1B5E20) : const Color(0xFFC8E6C9),
        ),
      'micro_fertilizer' => (
          '中微量',
          isDark ? const Color(0xFF006064) : const Color(0xFFB2EBF2),
        ),
      'growth_regulator' => (
          '调节剂',
          isDark ? const Color(0xFF795548) : const Color(0xFFFFECB3),
        ),
      _ => (
          '农药',
          isDark ? const Color(0xFF8E2424) : const Color(0xFFFFCDD2),
        ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              typeLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$plantName · ${log.inputNameSnapshot}',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${dateFmt.format(DateTime.fromMillisecondsSinceEpoch(log.appliedAt))} · '
                  '${log.amount} ${log.unit} (折算 ${log.resolvedMassGrams.toStringAsFixed(2)} g) · '
                  '${log.source == "check_in" ? "打卡" : "手动"}'
                  '${log.notes.isNotEmpty ? " · ${log.notes}" : ""}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 17),
            onPressed: () async {
              if (await confirmDeleteDialog(
                context,
                title: '删除记录',
                content: '确认删除「${log.inputNameSnapshot}」的这条记录吗？',
              )) {
                await provider.deleteApplicationLog(log.id);
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPlantStatsTab(
    BuildContext context,
    AgroProvider provider,
    DateFormat dateFmt,
  ) {
    final summary = provider.currentNutrientSummary;
    final cs = Theme.of(context).colorScheme;
    final mode = provider.analyticsMode;
    final microEntries = summary.microElementsG.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return RefreshIndicator(
      onRefresh: () => provider.syncNow(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(10),
        children: [
          _buildDateRangeCard(context, provider, dateFmt, showModeToggle: true),
          const SizedBox(height: 10),
          if (mode == 'macro') ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 600 ? 4 : 2;
                const spacing = 8.0;
                final cardWidth =
                    (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    MetricCard(
                      width: cardWidth,
                      title: '大量元素肥总量',
                      value: '${summary.macroFertilizerG.toStringAsFixed(1)} g',
                      dotColor: cs.primary,
                    ),
                    MetricCard(
                      width: cardWidth,
                      title: '纯氮 (N)',
                      value: '${summary.nG.toStringAsFixed(2)} g',
                      dotColor: AnalyticsColors.nColor,
                    ),
                    MetricCard(
                      width: cardWidth,
                      title: '五氧化二磷 (P₂O₅)',
                      value: '${summary.p2o5G.toStringAsFixed(2)} g',
                      dotColor: AnalyticsColors.pColor,
                    ),
                    MetricCard(
                      width: cardWidth,
                      title: '氧化钾 (K₂O)',
                      value: '${summary.k2oG.toStringAsFixed(2)} g',
                      dotColor: AnalyticsColors.kColor,
                    ),
                  ],
                );
              },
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
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 600 ? 3 : 2;
                const spacing = 8.0;
                final cardWidth =
                    (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    MetricCard(
                      width: cardWidth,
                      title: '中微量元素肥总量',
                      value: '${summary.microFertilizerG.toStringAsFixed(2)} g',
                      dotColor: AnalyticsColors.microColor,
                    ),
                    MetricCard(
                      width: cardWidth,
                      title: '有效元素合计',
                      value: '${summary.microElementsTotalG.toStringAsFixed(3)} g',
                      dotColor: cs.primary,
                    ),
                    MetricCard(
                      width: cardWidth,
                      title: '涉及元素种类',
                      value: '${microEntries.length} 种',
                      dotColor: AnalyticsColors.kColor,
                    ),
                  ],
                );
              },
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
        ],
      ),
    );
  }

  Widget _buildDateRangeCard(
    BuildContext context,
    AgroProvider provider,
    DateFormat dateFmt, {
    required bool showModeToggle,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (showModeToggle)
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'macro', label: Text('大量元素 (NPK)')),
                  ButtonSegment(value: 'micro', label: Text('中微量元素')),
                ],
                selected: {provider.analyticsMode},
                onSelectionChanged: (s) => provider.setAnalyticsMode(s.first),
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
                  setState(() => _rawPage = 0);
                  await provider.setAnalyticsDateRange(range.start, range.end);
                }
              },
            ),
            TextButton(
              onPressed: () {
                setState(() => _rawPage = 0);
                provider.resetAnalyticsDateRangeToYtd();
              },
              child: const Text('今年至今'),
            ),
          ],
        ),
      ),
    );
  }
}
