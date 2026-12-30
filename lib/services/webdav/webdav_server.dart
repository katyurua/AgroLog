import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:xml/xml.dart';
import '../../core/utils/app_logger.dart';

/// Built-in WebDAV Server for PC (Windows/macOS/Linux) so Android clients
/// can sync directly over LAN using the Joplin-style WebDAV protocol.
class LocalWebDavServer {
  HttpServer? _server;
  String? _rootDir;
  int _port = 8080;
  String _username = '';
  String _password = '';
  void Function()? _onDataChanged;

  bool get isRunning => _server != null;
  int get port => _port;
  String? get rootDir => _rootDir;

  Future<void> start({
    required String rootDir,
    int port = 8080,
    String username = '',
    String password = '',
    void Function()? onDataChanged,
  }) async {
    await stop();
    _rootDir = p.normalize(rootDir);
    _port = port;
    _username = username;
    _password = password;
    _onDataChanged = onDataChanged;

    final dir = Directory(_rootDir!);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final handler = const Pipeline()
        .addMiddleware(_authMiddleware)
        .addHandler(_handleRequest);

    _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, _port);
    AppLogger.instance.info(
        'WebDAVServer', 'WebDAV 服务端已启动: port=$_port, root=$_rootDir');
  }

  Future<void> stop() async {
    if (_server != null) {
      await _server?.close(force: true);
      _server = null;
      AppLogger.instance.info('WebDAVServer', 'WebDAV 服务端已停止');
    }
  }

  static Future<List<String>> getLocalIpAddresses() async {
    final ips = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback) {
            ips.add(addr.address);
          }
        }
      }
    } catch (_) {}
    return ips;
  }

  Handler _authMiddleware(Handler innerHandler) {
    return (Request request) async {
      if (_username.isNotEmpty || _password.isNotEmpty) {
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Basic ')) {
          return Response(
            401,
            headers: {'WWW-Authenticate': 'Basic realm="AgroLog WebDAV"'},
          );
        }
        String decoded;
        try {
          decoded = utf8.decode(base64Decode(authHeader.substring(6).trim()));
        } catch (_) {
          return Response(
            401,
            headers: {'WWW-Authenticate': 'Basic realm="AgroLog WebDAV"'},
          );
        }
        final sep = decoded.indexOf(':');
        final user = sep >= 0 ? decoded.substring(0, sep) : decoded;
        final pass = sep >= 0 ? decoded.substring(sep + 1) : '';
        if (user != _username || pass != _password) {
          return Response(
            401,
            headers: {'WWW-Authenticate': 'Basic realm="AgroLog WebDAV"'},
          );
        }
      }
      return innerHandler(request);
    };
  }

  String? _resolveSafePath(String urlPath) {
    String decoded;
    try {
      decoded = Uri.decodeComponent(urlPath);
    } catch (_) {
      return null;
    }
    final segments = decoded.split('/').where((s) => s.isNotEmpty).toList();
    final target = p.normalize(p.joinAll([_rootDir!, ...segments]));
    if (target != _rootDir && !p.isWithin(_rootDir!, target)) {
      return null;
    }
    return target;
  }

  void _notifyIfDataPath(String urlPath) {
    if (urlPath.contains('/items/') || urlPath.contains('/resources/')) {
      _onDataChanged?.call();
    }
  }

  Future<Response> _handleRequest(Request request) async {
    final method = request.method.toUpperCase();
    final urlPath = request.requestedUri.path;
    final targetPath = _resolveSafePath(urlPath);
    if (targetPath == null) {
      return Response.forbidden('Invalid path');
    }

    switch (method) {
      case 'OPTIONS':
        return Response.ok(
          '',
          headers: {
            'DAV': '1, 2',
            'Allow': 'OPTIONS, GET, HEAD, PUT, DELETE, PROPFIND, MKCOL, MOVE',
            'MS-Author-Via': 'DAV',
          },
        );

      case 'PROPFIND':
        return _handlePropfind(request, targetPath);

      case 'MKCOL':
        final dir = Directory(targetPath);
        if (await dir.exists() || await File(targetPath).exists()) {
          return Response(405, body: 'Already exists');
        }
        final parent = dir.parent;
        if (!await parent.exists()) {
          return Response(409, body: 'Parent does not exist');
        }
        await dir.create();
        return Response(201);

      case 'GET':
      case 'HEAD':
        final file = File(targetPath);
        if (!await file.exists()) {
          if (await Directory(targetPath).exists()) {
            return Response.ok('WebDAV Directory');
          }
          return Response.notFound('Not found');
        }
        final stat = await file.stat();
        final bytes = method == 'HEAD' ? <int>[] : await file.readAsBytes();
        final etag = _computeEtag(stat);
        return Response.ok(
          method == 'HEAD' ? null : bytes,
          headers: {
            'Content-Length': stat.size.toString(),
            'ETag': etag,
            'Last-Modified': HttpDate.format(stat.modified.toUtc()),
            'Content-Type': targetPath.endsWith('.json')
                ? 'application/json; charset=utf-8'
                : targetPath.endsWith('.webp')
                    ? 'image/webp'
                    : 'application/octet-stream',
          },
        );

      case 'PUT':
        final file = File(targetPath);
        if (!await file.parent.exists()) {
          await file.parent.create(recursive: true);
        }
        final existed = await file.exists();
        final builder = BytesBuilder(copy: false);
        await for (final chunk in request.read()) {
          builder.add(chunk);
        }
        final data = builder.toBytes();
        await file.writeAsBytes(data, flush: true);
        final stat = await file.stat();
        _notifyIfDataPath(urlPath);
        return Response(
          existed ? 204 : 201,
          headers: {'ETag': _computeEtag(stat)},
        );

      case 'DELETE':
        final file = File(targetPath);
        if (await file.exists()) {
          await file.delete();
          _notifyIfDataPath(urlPath);
          return Response(204);
        }
        final dir = Directory(targetPath);
        if (await dir.exists()) {
          await dir.delete(recursive: true);
          return Response(204);
        }
        return Response.notFound('Not found');

      case 'MOVE':
        final destHeader = request.headers['destination'];
        if (destHeader == null) return Response(400);
        Uri destUri;
        try {
          destUri = Uri.parse(destHeader);
        } catch (_) {
          return Response(400, body: 'Invalid Destination header');
        }
        final destPath = _resolveSafePath(destUri.path);
        if (destPath == null) return Response.forbidden('Invalid destination');
        final destParent = Directory(p.dirname(destPath));
        if (!await destParent.exists()) {
          return Response(409, body: 'Destination parent does not exist');
        }
        final file = File(targetPath);
        if (await file.exists()) {
          await file.rename(destPath);
          _notifyIfDataPath(urlPath);
          return Response(201);
        }
        final dir = Directory(targetPath);
        if (await dir.exists()) {
          await dir.rename(destPath);
          return Response(201);
        }
        return Response.notFound('Not found');

      default:
        return Response(405, body: 'Method not allowed');
    }
  }

  Future<Response> _handlePropfind(Request request, String targetPath) async {
    final depth = request.headers['depth'] ?? '1';
    final isDir = await Directory(targetPath).exists();
    final isFile = await File(targetPath).exists();
    if (!isDir && !isFile) {
      return Response.notFound('Not found');
    }

    final entities = <FileSystemEntity>[];
    if (isDir) {
      entities.add(Directory(targetPath));
      if (depth != '0') {
        await for (final child in Directory(targetPath).list()) {
          entities.add(child);
        }
      }
    } else {
      entities.add(File(targetPath));
    }

    final builder = XmlBuilder();
    builder.processing('xml', 'version="1.0" encoding="utf-8"');
    builder.element('D:multistatus', namespaces: {'DAV:': 'D'}, nest: () {
      for (final entity in entities) {
        final rel = p.relative(entity.path, from: _rootDir!);
        final hrefPath = rel == '.'
            ? '/'
            : '/${p.split(rel).map(Uri.encodeComponent).join('/')}';
        final entityIsDir = entity is Directory;
        final href = entityIsDir && !hrefPath.endsWith('/')
            ? '$hrefPath/'
            : hrefPath;
        final stat = entity.statSync();

        builder.element('D:response', nest: () {
          builder.element('D:href', nest: href);
          builder.element('D:propstat', nest: () {
            builder.element('D:prop', nest: () {
              builder.element('D:getlastmodified',
                  nest: HttpDate.format(stat.modified.toUtc()));
              builder.element('D:getetag', nest: _computeEtag(stat));
              if (entityIsDir) {
                builder.element('D:resourcetype', nest: () {
                  builder.element('D:collection');
                });
              } else {
                builder.element('D:resourcetype');
                builder.element('D:getcontentlength',
                    nest: stat.size.toString());
              }
            });
            builder.element('D:status', nest: 'HTTP/1.1 200 OK');
          });
        });
      }
    });

    final xmlStr = builder.buildDocument().toXmlString();
    return Response(
      207,
      body: xmlStr,
      headers: {'Content-Type': 'application/xml; charset=utf-8'},
    );
  }

  String _computeEtag(FileStat stat) {
    final raw = '${stat.size}-${stat.modified.millisecondsSinceEpoch}';
    return '"${md5.convert(utf8.encode(raw)).toString()}"';
  }
}
