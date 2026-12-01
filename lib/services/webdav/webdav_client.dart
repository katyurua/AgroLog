import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

class WebDavFileInfo {
  final String name;
  final String href;
  final bool isDirectory;
  final String etag;
  final int contentLength;
  final DateTime? lastModified;

  const WebDavFileInfo({
    required this.name,
    required this.href,
    required this.isDirectory,
    required this.etag,
    required this.contentLength,
    this.lastModified,
  });
}

class WebDavClient {
  final String baseUrl; // e.g. http://192.168.1.10:8080/AgroLog
  final String username;
  final String password;
  final http.Client _client;

  WebDavClient({
    required String baseUrl,
    this.username = '',
    this.password = '',
    http.Client? client,
  })  : baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _client = client ?? http.Client();

  Map<String, String> get _authHeaders {
    if (username.isEmpty && password.isEmpty) return {};
    final token = base64Encode(utf8.encode('$username:$password'));
    return {'Authorization': 'Basic $token'};
  }

  Uri _uri(String relativePath) {
    final clean = relativePath.startsWith('/')
        ? relativePath.substring(1)
        : relativePath;
    if (clean.isEmpty) return Uri.parse('$baseUrl/');
    return Uri.parse('$baseUrl/$clean');
  }

  Future<bool> testConnection() async {
    try {
      final req = http.Request('OPTIONS', _uri(''));
      req.headers.addAll(_authHeaders);
      final res = await _client.send(req).timeout(const Duration(seconds: 8));
      return res.statusCode >= 200 && res.statusCode < 400;
    } catch (_) {
      return false;
    }
  }

  Future<void> ensureDirectory(String relativePath) async {
    final parts =
        relativePath.split('/').where((s) => s.isNotEmpty).toList();
    var current = '';
    for (final part in parts) {
      current = current.isEmpty ? part : '$current/$part';
      final req = http.Request('MKCOL', _uri('$current/'));
      req.headers.addAll(_authHeaders);
      final res = await _client.send(req).timeout(const Duration(seconds: 10));
      // 201 Created, 405 Method Not Allowed (already exists), 301/409
      if (res.statusCode >= 400 &&
          res.statusCode != 405 &&
          res.statusCode != 409) {
        throw HttpException(
            'MKCOL failed ($current): HTTP ${res.statusCode}');
      }
    }
  }

  Future<List<WebDavFileInfo>> listDirectory(String relativePath) async {
    final targetUri = _uri(
        relativePath.isEmpty ? '' : (relativePath.endsWith('/') ? relativePath : '$relativePath/'));
    final req = http.Request('PROPFIND', targetUri);
    req.headers.addAll({
      ..._authHeaders,
      'Depth': '1',
      'Content-Type': 'application/xml; charset=utf-8',
    });
    req.body =
        '<?xml version="1.0" encoding="utf-8"?><D:propfind xmlns:D="DAV:"><D:allprop/></D:propfind>';

    final streamed =
        await _client.send(req).timeout(const Duration(seconds: 15));
    final body = await streamed.stream.bytesToString();
    if (streamed.statusCode == 404) return [];
    if (streamed.statusCode != 207 && streamed.statusCode != 200) {
      throw HttpException('PROPFIND failed: HTTP ${streamed.statusCode}');
    }

    final doc = XmlDocument.parse(body);
    final responses = doc.findAllElements('response', namespace: '*');
    final items = <WebDavFileInfo>[];
    final targetNorm = targetUri.path.endsWith('/')
        ? targetUri.path
        : '${targetUri.path}/';

    for (final resp in responses) {
      final href = resp.findElements('href', namespace: '*').firstOrNull?.innerText ?? '';
      final decodedHref = Uri.decodeComponent(Uri.parse(href).path);
      final normHref = decodedHref.endsWith('/') ? decodedHref : '$decodedHref/';
      // Skip the directory itself
      if (normHref == targetNorm) continue;

      final prop = resp
          .findAllElements('prop', namespace: '*')
          .firstOrNull;
      if (prop == null) continue;

      final isDir = prop
          .findElements('resourcetype', namespace: '*')
          .firstOrNull
          ?.findElements('collection', namespace: '*')
          .isNotEmpty ?? false;
      final etag = prop
              .findElements('getetag', namespace: '*')
              .firstOrNull
              ?.innerText
              .trim() ??
          '';
      final lenStr = prop
              .findElements('getcontentlength', namespace: '*')
              .firstOrNull
              ?.innerText
              .trim() ??
          '0';
      final modStr = prop
              .findElements('getlastmodified', namespace: '*')
              .firstOrNull
              ?.innerText
              .trim() ??
          '';

      DateTime? mod;
      if (modStr.isNotEmpty) {
        try {
          mod = HttpDate.parse(modStr);
        } catch (_) {}
      }

      final segments =
          decodedHref.split('/').where((s) => s.isNotEmpty).toList();
      final name = segments.isEmpty ? '' : segments.last;
      if (name.isEmpty) continue;

      items.add(WebDavFileInfo(
        name: name,
        href: href,
        isDirectory: isDir,
        etag: etag,
        contentLength: int.tryParse(lenStr) ?? 0,
        lastModified: mod,
      ));
    }
    return items;
  }

  Future<String> getText(String relativePath) async {
    final res = await _client
        .get(_uri(relativePath), headers: _authHeaders)
        .timeout(const Duration(seconds: 20));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('GET $relativePath failed: HTTP ${res.statusCode}');
    }
    return utf8.decode(res.bodyBytes);
  }

  Future<Uint8List> getBytes(String relativePath) async {
    final res = await _client
        .get(_uri(relativePath), headers: _authHeaders)
        .timeout(const Duration(seconds: 60));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('GET $relativePath failed: HTTP ${res.statusCode}');
    }
    return res.bodyBytes;
  }

  Future<String> putText(String relativePath, String content) async {
    return putBytes(relativePath, Uint8List.fromList(utf8.encode(content)));
  }

  Future<String> putBytes(String relativePath, Uint8List bytes) async {
    final res = await _client
        .put(
          _uri(relativePath),
          headers: {
            ..._authHeaders,
            'Content-Type': relativePath.endsWith('.json')
                ? 'application/json; charset=utf-8'
                : 'application/octet-stream',
          },
          body: bytes,
        )
        .timeout(const Duration(seconds: 60));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('PUT $relativePath failed: HTTP ${res.statusCode}');
    }
    return res.headers['etag'] ?? '';
  }

  Future<void> delete(String relativePath) async {
    final res = await _client
        .delete(_uri(relativePath), headers: _authHeaders)
        .timeout(const Duration(seconds: 15));
    if (res.statusCode >= 400 && res.statusCode != 404) {
      throw HttpException(
          'DELETE $relativePath failed: HTTP ${res.statusCode}');
    }
  }

  void close() => _client.close();
}
