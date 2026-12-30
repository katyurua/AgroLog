import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/agro_repository.dart';
import '../../providers/agro_provider.dart';
import '../widgets/confirm_delete_dialog.dart';

/// 已软删除数据回收站页面：支持一键恢复或永久清除
class RecycleBinScreen extends StatefulWidget {
  const RecycleBinScreen({super.key});

  @override
  State<RecycleBinScreen> createState() => _RecycleBinScreenState();
}

class _RecycleBinScreenState extends State<RecycleBinScreen> {
  List<DeletedRecordEntry> _entries = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await context.read<AgroProvider>().getDeletedRecords();
    if (!mounted) return;
    setState(() {
      _entries = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<AgroProvider>();
    final dateFmt = DateFormat('yyyy-MM-dd HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: Text('回收站 (${_entries.length})'),
        actions: [
          IconButton(
            tooltip: '刷新',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _entries.isEmpty
              ? const Center(child: Text('回收站为空，暂无已删除的记录。'))
              : ListView.builder(
                  padding: const EdgeInsets.all(10),
                  itemCount: _entries.length,
                  itemBuilder: (ctx, i) {
                    final entry = _entries[i];
                    final deletedStr = entry.deletedAt > 0
                        ? dateFmt.format(
                            DateTime.fromMillisecondsSinceEpoch(entry.deletedAt))
                        : '未知时间';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text('[${entry.typeLabel}] ${entry.title}'),
                        subtitle: Text('删除时间: $deletedStr'),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            TextButton.icon(
                              onPressed: () async {
                                await provider.restoreDeletedRecord(
                                    entry.table, entry.id);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context)
                                    ..clearSnackBars()
                                    ..showSnackBar(
                                      SnackBar(
                                          content: Text('已恢复: ${entry.title}')),
                                    );
                                }
                                await _load();
                              },
                              icon: const Icon(Icons.restore, size: 18),
                              label: const Text('恢复'),
                            ),
                            IconButton(
                              tooltip: '永久删除',
                              onPressed: () async {
                                if (!await confirmDeleteDialog(
                                  context,
                                  title: '永久删除',
                                  content: '确认永久删除「${entry.title}」吗？此操作无法撤销。',
                                )) {
                                  return;
                                }
                                await provider.purgeDeletedRecord(
                                    entry.table, entry.id);
                                await _load();
                              },
                              icon: const Icon(Icons.delete_forever_outlined),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
