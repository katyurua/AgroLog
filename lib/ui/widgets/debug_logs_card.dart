import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/utils/app_logger.dart';

class DebugLogsCard extends StatelessWidget {
  const DebugLogsCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLogger.instance,
      builder: (context, _) {
        final logger = AppLogger.instance;
        final lines = logger.lines.reversed.take(120).toList();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.bug_report_outlined, size: 18),
                        const SizedBox(width: 6),
                        Text('系统运行日志 (Debugging)',
                            style: Theme.of(context).textTheme.titleSmall),
                      ],
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.copy, size: 15),
                      label: const Text('复制'),
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: logger.exportText()));
                        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                          const SnackBar(duration: Duration(milliseconds: 1200), content: Text('已复制系统日志到剪贴板')),
                        );
                      },
                    ),
                    TextButton(
                      onPressed: () => logger.clearMemory(),
                      child: const Text('清空'),
                    ),
                  ],
                ),
                if (logger.logFilePath != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: SelectableText(
                      '日志文件: ${logger.logFilePath}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                Container(
                  height: 200,
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: lines.isEmpty
                      ? const Center(child: Text('暂无日志'))
                      : ListView.builder(
                          itemCount: lines.length,
                          itemBuilder: (_, i) => SelectableText(
                            lines[i],
                            style: const TextStyle(
                                fontFamily: 'monospace', fontSize: 11),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
