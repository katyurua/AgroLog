import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../providers/agro_provider.dart';
import '../../services/webdav/webdav_client.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/debug_logs_card.dart';
import 'recycle_bin_screen.dart';

class SettingsSyncScreen extends StatefulWidget {
  const SettingsSyncScreen({super.key});

  @override
  State<SettingsSyncScreen> createState() => _SettingsSyncScreenState();
}

class _SettingsSyncScreenState extends State<SettingsSyncScreen> {
  late TextEditingController _urlCtrl;
  late TextEditingController _userCtrl;
  late TextEditingController _passCtrl;

  late TextEditingController _srvPortCtrl;
  late TextEditingController _srvUserCtrl;
  late TextEditingController _srvPassCtrl;

  @override
  void initState() {
    super.initState();
    final p = context.read<AgroProvider>();
    _urlCtrl = TextEditingController(text: p.webdavUrl);
    _userCtrl = TextEditingController(text: p.webdavUser);
    _passCtrl = TextEditingController(text: p.webdavPass);
    _srvPortCtrl = TextEditingController(text: p.serverPort.toString());
    _srvUserCtrl = TextEditingController(text: p.serverUser);
    _srvPassCtrl = TextEditingController(text: p.serverPass);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _srvPortCtrl.dispose();
    _srvUserCtrl.dispose();
    _srvPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AgroProvider>();

    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('外观与主题模式',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'system', label: Text('跟随系统')),
                    ButtonSegment(value: 'light', label: Text('浅色')),
                    ButtonSegment(value: 'dark', label: Text('深色')),
                    ButtonSegment(value: 'oled', label: Text('OLED 纯黑')),
                  ],
                  selected: {provider.themeModeSetting},
                  onSelectionChanged: (s) => provider.setThemeMode(s.first),
                ),
                const SizedBox(height: 12),
                Text('打卡完成提示方式',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 'overlay', label: Text('顶部迷你胶囊 (默认)')),
                    ButtonSegment(value: 'inline', label: Text('按钮内联 ✓ + 震动')),
                  ],
                  selected: {provider.checkInFeedbackMode},
                  onSelectionChanged: (s) =>
                      provider.setCheckInFeedbackMode(s.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (provider.isDesktop) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.dns_outlined, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('PC 端内置 WebDAV 服务端',
                            style: Theme.of(context).textTheme.titleSmall),
                      ),
                      Switch(
                        value: provider.serverEnabled,
                        onChanged: (val) async {
                          final port =
                              int.tryParse(_srvPortCtrl.text.trim()) ?? 8080;
                          await provider.configureAndToggleServer(
                            enabled: val,
                            port: port,
                            user: _srvUserCtrl.text,
                            pass: _srvPassCtrl.text,
                          );
                          if (val && _urlCtrl.text.trim().isEmpty) {
                            _urlCtrl.text = provider.webdavUrl;
                          }
                        },
                      ),
                    ],
                  ),
                  const Text(
                    '开启后支持手机端直接双向同步，手机上传新数据或图片时 PC 会自动检测并拉取。注意：内置服务使用明文 HTTP + Basic 认证，请仅在受信任的局域网内启用。',
                    style: TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _srvPortCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: '端口', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _srvUserCtrl,
                          decoration: const InputDecoration(
                              labelText: '用户名 (可选)', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _srvPassCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                              labelText: '密码 (可选)', isDense: true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: () async {
                      final port =
                          int.tryParse(_srvPortCtrl.text.trim()) ?? 8080;
                      await provider.configureAndToggleServer(
                        enabled: provider.serverEnabled,
                        port: port,
                        user: _srvUserCtrl.text,
                        pass: _srvPassCtrl.text,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                          const SnackBar(duration: Duration(milliseconds: 1200), content: Text('服务端配置已更新')),
                        );
                      }
                    },
                    child: const Text('应用服务端设置'),
                  ),
                  if (provider.webDavServer.isRunning &&
                      provider.localIps.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text('手机端可填写以下同步地址：',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 12)),
                    ...provider.localIps.map((ip) {
                      final url =
                          'http://$ip:${provider.webDavServer.port}/AgroLog';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: SelectableText(url,
                            style: const TextStyle(fontSize: 13)),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy, size: 16),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: url));
                            ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                              SnackBar(content: Text('已复制: $url')),
                            );
                          },
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.sync, size: 20),
                    const SizedBox(width: 8),
                    Text('WebDAV 数据同步客户端 (Joplin 模式)',
                        style: Theme.of(context).textTheme.titleSmall),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'WebDAV 地址',
                    hintText: 'http://192.168.1.10:8080/AgroLog',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _userCtrl,
                        decoration: const InputDecoration(
                            labelText: '用户名', isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                            labelText: '密码', isDense: true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: provider.autoSyncIntervalSeconds,
                  decoration: const InputDecoration(
                    labelText: '定时自动同步频率',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('关闭定时自动同步')),
                    DropdownMenuItem(value: 15, child: Text('每 15 秒')),
                    DropdownMenuItem(value: 30, child: Text('每 30 秒')),
                    DropdownMenuItem(value: 60, child: Text('每 1 分钟 (默认)')),
                    DropdownMenuItem(value: 300, child: Text('每 5 分钟')),
                    DropdownMenuItem(value: 900, child: Text('每 15 分钟')),
                  ],
                  onChanged: (v) {
                    if (v != null) provider.setAutoSyncInterval(v);
                  },
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () async {
                        await provider.saveWebDavClientSettings(
                          url: _urlCtrl.text,
                          user: _userCtrl.text,
                          pass: _passCtrl.text,
                        );
                        final client = WebDavClient(
                          baseUrl: _urlCtrl.text.trim(),
                          username: _userCtrl.text.trim(),
                          password: _passCtrl.text,
                        );
                        final ok = await client.testConnection();
                        client.close();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                            SnackBar(
                              duration: const Duration(milliseconds: 1200),
                              content:
                                  Text(ok ? 'WebDAV 连接成功！' : '连接失败，请检查地址和认证'),
                            ),
                          );
                        }
                      },
                      child: const Text('保存并测试连接'),
                    ),
                    FilledButton.icon(
                      onPressed: provider.isSyncing
                          ? null
                          : () async {
                              await provider.saveWebDavClientSettings(
                                url: _urlCtrl.text,
                                user: _userCtrl.text,
                                pass: _passCtrl.text,
                              );
                              await provider.syncNow();
                            },
                      icon: const Icon(Icons.sync, size: 18),
                      label: const Text('立即双向同步'),
                    ),
                  ],
                ),
                if (provider.syncStatusMessage.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(provider.syncStatusMessage,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('图像日志 WebP 压缩设置',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: provider.imageMaxDimension,
                  decoration: const InputDecoration(
                      labelText: '最大边长分辨率', isDense: true),
                  items: const [
                    DropdownMenuItem(value: 1024, child: Text('1024 px')),
                    DropdownMenuItem(value: 1280, child: Text('1280 px')),
                    DropdownMenuItem(value: 1600, child: Text('1600 px (推荐)')),
                    DropdownMenuItem(value: 1920, child: Text('1920 px')),
                    DropdownMenuItem(value: 2560, child: Text('2560 px')),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      provider.saveImageSettings(v, provider.imageQuality);
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text('WebP 压缩质量: ${provider.imageQuality}%',
                    style: const TextStyle(fontSize: 13)),
                Slider(
                  value: provider.imageQuality.toDouble(),
                  min: 50,
                  max: 95,
                  divisions: 9,
                  label: '${provider.imageQuality}%',
                  onChanged: (v) => provider.saveImageSettings(
                      provider.imageMaxDimension, v.round()),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: const Text('导出全量数据备份 (JSON)'),
                subtitle: const Text('导出所有植物、肥药库、打卡与日志记录'),
                onTap: () async {
                  final jsonStr = await provider.repo.exportAllToJson();
                  final path = await FilePicker.platform.saveFile(
                    dialogTitle: '保存 JSON 备份',
                    fileName: 'agro_log_backup.json',
                  );
                  if (path != null) {
                    await File(path).writeAsString(jsonStr);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(content: Text('已导出至 $path')),
                        );
                    }
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: const Text('导出施用台账 (CSV)'),
                subtitle: const Text('生成兼容 Excel 的 UTF-8 CSV 施肥施药明细'),
                onTap: () async {
                  final csvStr = await provider.repo.exportApplicationLogsToCsv();
                  final path = await FilePicker.platform.saveFile(
                    dialogTitle: '保存 CSV 台账',
                    fileName: 'agro_log_applications.csv',
                  );
                  if (path != null) {
                    await File(path).writeAsString(csvStr);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(content: Text('已导出 CSV 至 $path')),
                        );
                    }
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text('从 JSON 备份导入恢复'),
                subtitle: const Text('合并导入本地备份文件（同 ID 记录将被更新）'),
                onTap: () async {
                  final picked = await FilePicker.platform.pickFiles(
                    dialogTitle: '选择 JSON 备份文件',
                    type: FileType.custom,
                    allowedExtensions: ['json'],
                  );
                  final filePath = picked?.files.single.path;
                  if (filePath == null) return;
                  try {
                    final content = await File(filePath).readAsString();
                    final res = await provider.importBackupJson(content);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              '导入完成：成功 ${res.imported} 条，跳过 ${res.skipped} 条',
                            ),
                          ),
                        );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(content: Text('导入失败: $e')),
                        );
                    }
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.restore_from_trash_outlined),
                title: const Text('回收站 (已删除数据)'),
                subtitle: const Text('查看、恢复或永久清除软删除的记录'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RecycleBinScreen()),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('预制测试数据 (Demo)',
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                const Text(
                  '可一键生成含肥药、植物、打卡、多月施肥记录及 WebP 图志的测试数据，随时一键清除且不影响个人数据。',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        await provider.generateDemoData();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                            const SnackBar(duration: Duration(milliseconds: 1200), content: Text('已生成预制测试数据')),
                          );
                        }
                      },
                      icon: const Icon(Icons.auto_fix_high, size: 16),
                      label: const Text('生成预制数据'),
                    ),
                    OutlinedButton.icon(
                      onPressed: provider.hasDemoData
                          ? () async {
                              if (!await confirmDeleteDialog(context, title: '清除预制数据', content: '确认删除所有预制测试数据吗？')) return;
                              await provider.clearDemoData();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
                                  const SnackBar(duration: Duration(milliseconds: 1200), content: Text('已一键清除预制数据')),
                                );
                              }
                            }
                          : null,
                      icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                      label: const Text('一键删除预制数据'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const DebugLogsCard(),
      ],
    );
  }
}
