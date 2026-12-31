import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../data/models/photo_log.dart';
import '../../providers/agro_provider.dart';
import '../../services/image_service.dart';
import '../widgets/confirm_delete_dialog.dart';

class PhotoLogsScreen extends StatefulWidget {
  const PhotoLogsScreen({super.key});

  @override
  State<PhotoLogsScreen> createState() => _PhotoLogsScreenState();
}

class _PhotoLogsScreenState extends State<PhotoLogsScreen> {
  String? _selectedTag;
  String? _selectedPlantId;
  DateTime? _startDate;
  DateTime? _endDate;
  String _viewMode = 'grid'; // 'grid' | 'list' | 'gallery'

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

    final safePlantId =
        provider.plants.any((p) => p.id == _selectedPlantId)
            ? _selectedPlantId
            : null;

    final filtered = provider.photoLogs.where((log) {
      if (_selectedTag != null && !log.tags.contains(_selectedTag)) {
        return false;
      }
      if (safePlantId != null && log.plantId != safePlantId) {
        return false;
      }
      if (_startDate != null) {
        final startMs =
            DateTime(_startDate!.year, _startDate!.month, _startDate!.day)
                .millisecondsSinceEpoch;
        if (log.loggedAt < startMs) return false;
      }
      if (_endDate != null) {
        final endMs = DateTime(
                _endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59, 999)
            .millisecondsSinceEpoch;
        if (log.loggedAt > endMs) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 120, maxWidth: 190),
                      child: DropdownButton<String?>(
                        value: safePlantId,
                        isExpanded: true,
                        hint: const Text('全部植物'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('全部植物')),
                          ...provider.plants.map((p) =>
                              DropdownMenuItem<String?>(
                                  value: p.id, child: Text(p.name))),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedPlantId = v),
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.date_range, size: 15),
                      label: Text(
                        (_startDate != null && _endDate != null)
                            ? '${dateFmt.format(_startDate!)} ~ ${dateFmt.format(_endDate!)}'
                            : '按时间筛选',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final range = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(1990),
                          lastDate:
                              DateTime.now().add(const Duration(days: 1)),
                          initialDateRange: (_startDate != null &&
                                  _endDate != null)
                              ? DateTimeRange(
                                  start: _startDate!, end: _endDate!)
                              : null,
                        );
                        if (range != null) {
                          setState(() {
                            _startDate = range.start;
                            _endDate = range.end;
                          });
                        }
                      },
                    ),
                    if (_startDate != null || _endDate != null)
                      IconButton(
                        tooltip: '清除时间筛选',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.clear, size: 16),
                        onPressed: () => setState(() {
                          _startDate = null;
                          _endDate = null;
                        }),
                      ),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                            value: 'grid',
                            icon: Icon(Icons.grid_view, size: 16),
                            tooltip: '平铺缩略图'),
                        ButtonSegment(
                            value: 'list',
                            icon: Icon(Icons.view_list, size: 16),
                            tooltip: '图文列表'),
                        ButtonSegment(
                            value: 'gallery',
                            icon: Icon(Icons.view_agenda_outlined, size: 16),
                            tooltip: '大图画廊'),
                      ],
                      selected: {_viewMode},
                      onSelectionChanged: (s) =>
                          setState(() => _viewMode = s.first),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: const Text('全部标签',
                            style: TextStyle(fontSize: 12)),
                        selected: _selectedTag == null,
                        onSelected: (_) => setState(() => _selectedTag = null),
                      ),
                      const SizedBox(width: 4),
                      ...allTags.map((tag) => Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(tag,
                                  style: const TextStyle(fontSize: 12)),
                              selected: _selectedTag == tag,
                              onSelected: (sel) => setState(
                                  () => _selectedTag = sel ? tag : null),
                            ),
                          )),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => provider.syncNow(),
              child: filtered.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('暂无匹配的图像日志，点击右下角上传记录')),
                      ],
                    )
                  : switch (_viewMode) {
                      'list' => _buildListView(
                          context, provider, filtered, plantMap, dateFmt),
                      'gallery' => _buildGalleryView(
                          context, provider, filtered, plantMap, dateFmt),
                      _ => _buildGridView(
                          context, provider, filtered, plantMap, dateFmt),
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

  Widget _buildGridView(
    BuildContext context,
    AgroProvider provider,
    List<PhotoLog> items,
    Map<String, String> plantMap,
    DateFormat dateFmt,
  ) {
    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(10),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.8,
      ),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final log = items[idx];
        final dt = DateTime.fromMillisecondsSinceEpoch(log.loggedAt);
        final plantName = log.plantId != null ? plantMap[log.plantId] : null;
        return Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _PhotoThumbnail(
                  filename: log.imageFilename,
                  fit: BoxFit.contain,
                  onTap: (file) => _showFullImage(context, file),
                ),
              ),
              InkWell(
                onTap: () => _showEditPhotoDialog(context, log),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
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
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                          InkWell(
                            onTap: () async {
                            if (await confirmDeleteDialog(context, title: '删除图像日志', content: '确认删除这条图像日志吗？')) {
                              await provider.deletePhotoLog(log.id);
                            }
                          },
                            child: const Icon(Icons.delete_outline, size: 15),
                          ),
                        ],
                      ),
                      if (log.caption.isNotEmpty)
                        Text(
                          log.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (log.tags.isNotEmpty)
                        Text(
                          log.tags.map((t) => '#$t').join(' '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildListView(
    BuildContext context,
    AgroProvider provider,
    List<PhotoLog> items,
    Map<String, String> plantMap,
    DateFormat dateFmt,
  ) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(10),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final log = items[idx];
        final dt = DateTime.fromMillisecondsSinceEpoch(log.loggedAt);
        final plantName = log.plantId != null ? plantMap[log.plantId] : null;
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child: _PhotoThumbnail(
                      filename: log.imageFilename,
                      fit: BoxFit.cover,
                      onTap: (file) => _showFullImage(context, file),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => _showEditPhotoDialog(context, log),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${dateFmt.format(dt)}${plantName != null ? " · $plantName" : ""}',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const Spacer(),
                            InkWell(
                              onTap: () async {
                            if (await confirmDeleteDialog(context, title: '删除图像日志', content: '确认删除这条图像日志吗？')) {
                              await provider.deletePhotoLog(log.id);
                            }
                          },
                              child: const Icon(Icons.delete_outline, size: 17),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          log.caption.isNotEmpty
                              ? log.caption
                              : '（点击编辑文字说明）',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (log.tags.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: log.tags
                                .map((t) => Chip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text('#$t',
                                          style: const TextStyle(fontSize: 11)),
                                    ))
                                .toList(),
                          ),
                        ],
                      ],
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

  Widget _buildGalleryView(
    BuildContext context,
    AgroProvider provider,
    List<PhotoLog> items,
    Map<String, String> plantMap,
    DateFormat dateFmt,
  ) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(10),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final log = items[idx];
        final dt = DateTime.fromMillisecondsSinceEpoch(log.loggedAt);
        final plantName = log.plantId != null ? plantMap[log.plantId] : null;
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 280,
                width: double.infinity,
                child: _PhotoThumbnail(
                  filename: log.imageFilename,
                  fit: BoxFit.contain,
                  onTap: (file) => _showFullImage(context, file),
                ),
              ),
              InkWell(
                onTap: () => _showEditPhotoDialog(context, log),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '${dateFmt.format(dt)}${plantName != null ? " · $plantName" : ""}',
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          const Spacer(),
                          Text('WebP ${log.imageWidth}x${log.imageHeight}',
                              style: Theme.of(context).textTheme.bodySmall),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            onPressed: () async {
                            if (await confirmDeleteDialog(context, title: '删除图像日志', content: '确认删除这条图像日志吗？')) {
                              await provider.deletePhotoLog(log.id);
                            }
                          },
                          ),
                        ],
                      ),
                      if (log.caption.isNotEmpty) Text(log.caption),
                      if (log.tags.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            log.tags.map((t) => '#$t').join(' '),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showFullImage(BuildContext context, File file) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black54,
            foregroundColor: Colors.white,
            title: const Text('查看大图 (支持缩放与拖拽)'),
          ),
          body: SizedBox.expand(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 6.0,
              child: Center(
                child: Image.file(file, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showEditPhotoDialog(BuildContext context, PhotoLog log) async {
    final provider = context.read<AgroProvider>();
    final captionCtrl = TextEditingController(text: log.caption);
    final customTagCtrl = TextEditingController();
    DateTime loggedAt = DateTime.fromMillisecondsSinceEpoch(log.loggedAt);
    String? plantId =
        provider.plants.any((p) => p.id == log.plantId) ? log.plantId : null;
    final selectedTags = Set<String>.from(log.tags);
    final allPresetTags = <String>{..._presetTags, ...log.tags};

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          title: const Text('编辑图像日志'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                    title: const Text('日志日期'),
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
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: '文字说明'),
                  ),
                  const SizedBox(height: 12),
                  const Text('选择标签：'),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: allPresetTags.map((t) {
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
                              allPresetTags.add(t);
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
              onPressed: () async {
                await provider.updatePhotoLog(log.copyWith(
                  plantId: plantId,
                  loggedAt: loggedAt.millisecondsSinceEpoch,
                  caption: captionCtrl.text.trim(),
                  tags: selectedTags.toList(),
                ));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('保存修改'),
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
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          title: const Text('添加图像日志 (自动转 WebP)'),
          content: SizedBox(
            width: double.maxFinite,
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
                ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                  const SnackBar(duration: Duration(milliseconds: 1200), 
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

class _PhotoThumbnail extends StatelessWidget {
  final String filename;
  final BoxFit fit;
  final void Function(File file) onTap;

  const _PhotoThumbnail({
    required this.filename,
    required this.fit,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: ImageService.resolveLocalImagePath(filename),
      builder: (_, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final file = File(snap.data!);
        if (!file.existsSync()) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(8),
              child: Text('未同步图片',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
            ),
          );
        }
        return InkWell(
          onTap: () => onTap(file),
          child: Container(
            width: double.infinity,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Image.file(file, fit: fit),
          ),
        );
      },
    );
  }
}
