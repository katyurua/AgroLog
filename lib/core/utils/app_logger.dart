import 'dart:collection';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

class AppLogger extends ChangeNotifier {
  static final AppLogger instance = AppLogger._();
  AppLogger._();

  static const int _maxMemoryLines = 600;
  static const int _maxFileBytes = 2 * 1024 * 1024; // 2 MB

  final ListQueue<String> _lines = ListQueue<String>(_maxMemoryLines);
  File? _logFile;

  List<String> get lines => _lines.toList(growable: false);
  String? get logFilePath => _logFile?.path;

  Future<void> init(String appDataDir) async {
    try {
      final logDir = Directory(p.join(appDataDir, 'logs'));
      if (!await logDir.exists()) {
        await logDir.create(recursive: true);
      }
      final file = File(p.join(logDir.path, 'agro_log.log'));
      if (await file.exists() && await file.length() > _maxFileBytes) {
        final backup = File(p.join(logDir.path, 'agro_log.old.log'));
        if (await backup.exists()) await backup.delete();
        await file.rename(backup.path);
      }
      _logFile = file;
      info('Logger', '日志系统已初始化: ${file.path}');
    } catch (e) {
      debugPrint('AppLogger init failed: $e');
    }
  }

  void info(String tag, String message) => _write('INFO', tag, message);
  void warn(String tag, String message) => _write('WARN', tag, message);
  void error(String tag, String message, [Object? err, StackTrace? st]) {
    final extra = err != null ? ' | $err' : '';
    final trace = st != null ? '\n$st' : '';
    _write('ERROR', tag, '$message$extra$trace');
  }

  void _write(String level, String tag, String message) {
    final ts = DateTime.now().toIso8601String();
    final entry = '[$ts] [$level] [$tag] $message';
    if (_lines.length >= _maxMemoryLines) {
      _lines.removeFirst();
    }
    _lines.addLast(entry);
    debugPrint(entry);

    final file = _logFile;
    if (file != null) {
      try {
        file.writeAsStringSync('$entry\n', mode: FileMode.append, flush: false);
      } catch (_) {}
    }
    notifyListeners();
  }

  String exportText() => _lines.join('\n');

  void clearMemory() {
    _lines.clear();
    notifyListeners();
  }
}
