import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import '../../services/image_service.dart';

class PhotoLogsScreen extends StatefulWidget {
  const PhotoLogsScreen({super.key});

  @override
  State<PhotoLogsScreen> createState() => _PhotoLogsScreenState();
}

class _PhotoLogsScreenState extends State<PhotoLogsScreen> {
  String? _selectedTag;
  String? _selectedPlantId;

  static const List<String> _presetTags = [
    '落叶',
    '萌芽',
    '开花',
    '坐果',
    '病虫害',
    '修剪',
    '施肥后',
    '收获',
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();
    final dateFmt = DateFormat('yyyy-MM-dd');
    final plantMap = {for (final p in provider.plants) p.id: p.name};

    final allTags = <String>{..._presetTags};
    for (final log in provider.photoLogs) {
      allTags.addAll(log.tags);
    }

    final filtered = provider.photoLogs.where((log) {
      if (_selectedTag != null && !log.tags.contains(_selectedTag)) {
        return false;
      }
      if (_selectedPlantId != null && log.plantId != _selectedPlantId) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(
                          label: const Text('全部标签'),
                          selected: _selectedTag == null,
                          onSelected: (_) =>
                              setState(() => _selectedTag = null),
                        ),
                        const SizedBox(width: 6),
                        ...allTags.map((tag) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(tag),
                                selected: _selectedTag == tag,
                                onSelected: (sel) => setState(
                                    () => _selectedTag = sel ? tag : null),
                              ),
                            )),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String?>(
                  value: _selectedPlantId,
                  hint: const Text('全部植物'),
                  items: [
                    const DropdownMenuItem<String?>(
                        value: null, child: Text('全部植物')),
                    ...provider.plants.map((p) => DropdownMenuItem<String?>(
                        value: p.id, child: Text(p.name))),
                  ],
                  onChanged: (v) => setState(() => _selectedPlantId = v),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('暂无匹配的图像日志，点击右下角上传记录'))
                : GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 250,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.78,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final log = filtered[idx];
                      final dt =
                          DateTime.fromMillisecondsSinceEpoch(log.loggedAt);
                      final plantName =
                          log.plantId != null ? plantMap[log.plantId] : null;
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: FutureBuilder<String>(
                                future: ImageService.resolveLocalImagePath(
                                    log.imageFilename),
                                builder: (_, snap) {
                                  if (!snap.hasData) {
                                    return const Center(
                                        child: CircularProgressIndicator());
                                  }
                                  final file = File(snap.data!);
                                  if (!file.existsSync()) {
                                    return const Center(
                                      child: Padding(
                                        padding: EdgeInsets.all(8),
                                        child: Text('未同步图片',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(fontSize: 12)),
                                      ),
                                    );
                                  }
                                  return InkWell(
                                    onTap: () => _showFullImage(context, file),
                                    child: Container(
                                      width: double.infinity,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest,
                                      child: Image.file(
                                        file,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${dateFmt.format(dt)}${plantName != null ? " · $plantName" : ""}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium,
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () =>
                                            provider.deletePhotoLog(log.id),
                                        child: const Padding(
                                          padding: EdgeInsets.all(2),
                                          child: Icon(Icons.delete_outline,
                                              size: 16),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (log.caption.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      log.caption,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                  if (log.tags.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      log.tags.map((t) => '#$t').join(' '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddPhotoDialog(context),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('新增图像日志'),
      ),
    );
  }

  void _showFullImage(BuildContext context, File file) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5.0,
                child: Image.file(file, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 16,
              right: 16,
              child: IconButton.filled(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddPhotoDialog(BuildContext context) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !context.mounted) return;

    final provider = context.read<AgroProvider>();
    final captionCtrl = TextEditingController();
    final customTagCtrl = TextEditingController();
    DateTime loggedAt = DateTime.now();
    String? plantId =
        provider.plants.isNotEmpty ? provider.plants.first.id : null;
    final selectedTags = <String>{};

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('添加图像日志 (自动转 WebP)'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('已选图片: ${picked.name}',
                      style: Theme.of(ctx).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    value: plantId,
                    decoration: const InputDecoration(labelText: '关联植物 (可选)'),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('不关联特定植物')),
                      ...provider.plants.map((p) => DropdownMenuItem<String?>(
                          value: p.id, child: Text(p.name))),
                    ],
                    onChanged: (v) => setState(() => plantId = v),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('日志日期 (默认今天，可改期补录)'),
                    subtitle: Text(DateFormat('yyyy-MM-dd').format(loggedAt)),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: loggedAt,
                        firstDate: DateTime(1990),
                        lastDate: DateTime.now().add(const Duration(days: 1)),
                      );
                      if (d != null) setState(() => loggedAt = d);
                    },
                  ),
                  TextField(
                    controller: captionCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: '文字说明'),
                  ),
                  const SizedBox(height: 12),
                  const Text('选择标签：'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _presetTags.map((t) {
                      final sel = selectedTags.contains(t);
                      return FilterChip(
                        label: Text(t),
                        selected: sel,
                        onSelected: (v) => setState(() {
                          if (v) {
                            selectedTags.add(t);
                          } else {
                            selectedTags.remove(t);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: customTagCtrl,
                          decoration:
                              const InputDecoration(labelText: '自定义标签'),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final t = customTagCtrl.text.trim();
                          if (t.isNotEmpty) {
                            setState(() {
                              selectedTags.add(t);
                              customTagCtrl.clear();
                            });
                          }
                        },
                        child: const Text('添加'),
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
              onPressed: () {
                provider.addPhotoLogNonBlocking(
                  sourceImagePath: picked.path,
                  caption: captionCtrl.text.trim(),
                  loggedAt: loggedAt,
                  tags: selectedTags.toList(),
                  plantId: plantId,
                );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('已加入后台处理队列，正在压缩为 WebP (不阻塞操作)')),
                );
              },
              child: const Text('后台保存'),
            ),
          ],
        ),
      ),
    );
  }
}
