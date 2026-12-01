import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/utils/app_logger.dart';
import '../../providers/agro_provider.dart';
import '../../services/webdav/webdav_client.dart';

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
      padding: const EdgeInsets.all(16),
      children: [
        if (provider.isDesktop) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.dns_outlined),
                      const SizedBox(width: 8),
                      Text('PC 端内置 WebDAV 服务端',
                          style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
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
                    '开启后，手机端可通过局域网直接同步数据与 WebP 图像（类似 Joplin WebDAV 模式）。',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _srvPortCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: '端口'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _srvUserCtrl,
                          decoration:
                              const InputDecoration(labelText: '用户名 (可选)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _srvPassCtrl,
                          obscureText: true,
                          decoration:
                              const InputDecoration(labelText: '密码 (可选)'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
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
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('服务端配置已更新')),
                        );
                      }
                    },
                    child: const Text('应用服务端设置'),
                  ),
                  if (provider.webDavServer.isRunning &&
                      provider.localIps.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text('手机端可填写以下同步地址：',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    ...provider.localIps.map((ip) {
                      final url =
                          'http://$ip:${provider.webDavServer.port}/AgroLog';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: SelectableText(url),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: url));
                            ScaffoldMessenger.of(context).showSnackBar(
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
          const SizedBox(height: 16),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.sync),
                    const SizedBox(width: 8),
                    Text('WebDAV 数据同步客户端 (Joplin 模式)',
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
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
                        decoration: const InputDecoration(labelText: '用户名'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _passCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: '密码'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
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
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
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
                      icon: const Icon(Icons.sync),
                      label: const Text('立即双向同步'),
                    ),
                  ],
                ),
                if (provider.syncStatusMessage.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(provider.syncStatusMessage,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('图像日志 WebP 压缩设置',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: provider.imageMaxDimension,
                  decoration: const InputDecoration(labelText: '最大边长分辨率'),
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
                const SizedBox(height: 12),
                Text('WebP 压缩质量: ${provider.imageQuality}%'),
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
        const SizedBox(height: 16),
        Card(
          child: ListTile(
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('已导出至 $path')),
                  );
                }
              }
            },
          ),
        ),
        const SizedBox(height: 16),
        _DebugLogsCard(),
      ],
    );
  }
}

class _DebugLogsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLogger.instance,
      builder: (context, _) {
        final logger = AppLogger.instance;
        final lines = logger.lines.reversed.take(120).toList();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bug_report_outlined),
                    const SizedBox(width: 8),
                    Text('系统运行日志 (Debugging)',
                        style: Theme.of(context).textTheme.titleMedium),
                    const Spacer(),
                    TextButton.icon(
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('复制日志'),
                      onPressed: () {
                        Clipboard.setData(
                            ClipboardData(text: logger.exportText()));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已复制系统日志到剪贴板')),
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
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SelectableText(
                      '日志文件: ${logger.logFilePath}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                Container(
                  height: 220,
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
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
