import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../data/db/database_helper.dart';
import '../../data/models/photo_log.dart';
import '../../data/repositories/agro_repository.dart';
import 'webdav_client.dart';

class SyncResult {
  final int uploadedItems;
  final int downloadedItems;
  final int uploadedResources;
  final int downloadedResources;
  final int conflictsResolved;
  final DateTime completedAt;

  const SyncResult({
    required this.uploadedItems,
    required this.downloadedItems,
    required this.uploadedResources,
    required this.downloadedResources,
    required this.conflictsResolved,
    required this.completedAt,
  });
}

/// Joplin-style WebDAV Sync Engine:
/// - /locks/<clientId>.lock for mutual exclusion (stale > 5 min ignored)
/// - /items/<uuid>.json for all records & soft-delete tombstones
/// - /resources/<uuid>.webp for WebP photo log binaries
class WebDavSyncEngine {
  final AgroRepository _repo;
  final WebDavClient _client;
  final String _clientId;

  WebDavSyncEngine({
    required AgroRepository repo,
    required WebDavClient client,
    String? clientId,
  })  : _repo = repo,
        _client = client,
        _clientId = clientId ?? const Uuid().v4();

  Future<SyncResult> synchronize({
    void Function(String message)? onProgress,
  }) async {
    onProgress?.call('正在检查远程 WebDAV 目录...');
    await _client.ensureDirectory('');
    await _client.ensureDirectory('locks');
    await _client.ensureDirectory('items');
    await _client.ensureDirectory('resources');

    final lockPath = 'locks/$_clientId.lock';
    await _acquireLock(lockPath);

    int uploadedItems = 0;
    int downloadedItems = 0;
    int uploadedResources = 0;
    int downloadedResources = 0;
    int conflictsResolved = 0;

    try {
      onProgress?.call('正在比对本地与远程数据...');
      final remoteItemsList = await _client.listDirectory('items');
      final remoteMap = <String, WebDavFileInfo>{};
      for (final f in remoteItemsList) {
        if (!f.isDirectory && f.name.endsWith('.json')) {
          final id = f.name.substring(0, f.name.length - 5);
          remoteMap[id] = f;
        }
      }

      final localEntities = await _repo.getAllSyncEntities();
      final localMap = {for (final e in localEntities) e.id: e};
      final syncStateMap = await _repo.getSyncStateMap();

      // 1. Handle remote items (new on remote, updated on remote, or conflict)
      for (final entry in remoteMap.entries) {
        final id = entry.key;
        final remoteInfo = entry.value;
        final state = syncStateMap[id];
        final localEntity = localMap[id];

        final remoteChanged = state == null ||
            (remoteInfo.etag.isNotEmpty &&
                remoteInfo.etag != state['remote_etag']);
        final localChanged = localEntity != null &&
            (state == null ||
                localEntity.updatedAt > (state['local_updated_at'] as int));

        if (localEntity == null) {
          // New on remote -> download
          final text = await _client.getText('items/$id.json');
          final json = jsonDecode(text) as Map<String, dynamic>;
          await _repo.upsertFromSyncJson(json);
          final remoteUpdatedAt = (json['updated_at'] as int?) ?? 0;
          await _repo.upsertSyncState(
            itemId: id,
            itemType: (json['type_'] as String?) ?? 'unknown',
            remoteEtag: remoteInfo.etag,
            remoteUpdatedAt: remoteUpdatedAt,
            localUpdatedAt: remoteUpdatedAt,
          );
          downloadedItems++;
        } else if (remoteChanged && !localChanged) {
          // Updated on remote only -> download
          final text = await _client.getText('items/$id.json');
          final json = jsonDecode(text) as Map<String, dynamic>;
          await _repo.upsertFromSyncJson(json);
          final remoteUpdatedAt = (json['updated_at'] as int?) ?? 0;
          await _repo.upsertSyncState(
            itemId: id,
            itemType: localEntity.syncType,
            remoteEtag: remoteInfo.etag,
            remoteUpdatedAt: remoteUpdatedAt,
            localUpdatedAt: remoteUpdatedAt,
          );
          downloadedItems++;
        } else if (remoteChanged && localChanged) {
          // Conflict -> Last-Write-Wins by updated_at
          final text = await _client.getText('items/$id.json');
          final json = jsonDecode(text) as Map<String, dynamic>;
          final remoteUpdatedAt = (json['updated_at'] as int?) ?? 0;
          if (remoteUpdatedAt > localEntity.updatedAt) {
            await _repo.upsertFromSyncJson(json);
            await _repo.upsertSyncState(
              itemId: id,
              itemType: localEntity.syncType,
              remoteEtag: remoteInfo.etag,
              remoteUpdatedAt: remoteUpdatedAt,
              localUpdatedAt: remoteUpdatedAt,
            );
            downloadedItems++;
          } else {
            final newEtag = await _client.putText(
              'items/$id.json',
              jsonEncode(localEntity.toJson()),
            );
            await _repo.upsertSyncState(
              itemId: id,
              itemType: localEntity.syncType,
              remoteEtag: newEtag,
              remoteUpdatedAt: localEntity.updatedAt,
              localUpdatedAt: localEntity.updatedAt,
            );
            uploadedItems++;
          }
          conflictsResolved++;
        } else if (!remoteChanged && localChanged) {
          // Updated locally only -> upload
          final newEtag = await _client.putText(
            'items/$id.json',
            jsonEncode(localEntity.toJson()),
          );
          await _repo.upsertSyncState(
            itemId: id,
            itemType: localEntity.syncType,
            remoteEtag: newEtag,
            remoteUpdatedAt: localEntity.updatedAt,
            localUpdatedAt: localEntity.updatedAt,
          );
          uploadedItems++;
        }
      }

      // 2. Upload local items that do not exist on remote yet
      for (final localEntity in localEntities) {
        if (!remoteMap.containsKey(localEntity.id)) {
          final newEtag = await _client.putText(
            'items/${localEntity.id}.json',
            jsonEncode(localEntity.toJson()),
          );
          await _repo.upsertSyncState(
            itemId: localEntity.id,
            itemType: localEntity.syncType,
            remoteEtag: newEtag,
            remoteUpdatedAt: localEntity.updatedAt,
            localUpdatedAt: localEntity.updatedAt,
          );
          uploadedItems++;
        }
      }

      // 3. Sync WebP image resources
      onProgress?.call('正在同步 WebP 图像资源...');
      final imagesDir = await DatabaseHelper.instance.getImagesDir();
      final remoteResources = await _client.listDirectory('resources');
      final remoteResNames = {
        for (final r in remoteResources)
          if (!r.isDirectory) r.name
      };

      final allPhotos = await _repo.getPhotoLogs();
      for (final PhotoLog photo in allPhotos) {
        final localFile = File(p.join(imagesDir, photo.imageFilename));
        final hasLocal = await localFile.exists();
        final hasRemote = remoteResNames.contains(photo.imageFilename);

        if (hasLocal && !hasRemote) {
          final bytes = await localFile.readAsBytes();
          await _client.putBytes('resources/${photo.imageFilename}', bytes);
          uploadedResources++;
        } else if (!hasLocal && hasRemote) {
          final bytes =
              await _client.getBytes('resources/${photo.imageFilename}');
          await localFile.writeAsBytes(bytes, flush: true);
          downloadedResources++;
        }
      }

      await _repo.setSetting(
          'last_sync_time', DateTime.now().millisecondsSinceEpoch.toString());

      return SyncResult(
        uploadedItems: uploadedItems,
        downloadedItems: downloadedItems,
        uploadedResources: uploadedResources,
        downloadedResources: downloadedResources,
        conflictsResolved: conflictsResolved,
        completedAt: DateTime.now(),
      );
    } finally {
      await _client.delete(lockPath).catchError((_) {});
    }
  }

  Future<void> _acquireLock(String lockPath) async {
    final existingLocks = await _client.listDirectory('locks');
    final now = DateTime.now().toUtc();
    for (final lock in existingLocks) {
      if (lock.name == '$_clientId.lock') continue;
      final mod = lock.lastModified;
      if (mod != null && now.difference(mod.toUtc()).inMinutes < 5) {
        throw StateError('另一个设备正在同步中 (${lock.name})，请稍后再试');
      }
    }
    await _client.putText(
      lockPath,
      jsonEncode({
        'clientId': _clientId,
        'lockedAt': now.toIso8601String(),
      }),
    );
  }
}
