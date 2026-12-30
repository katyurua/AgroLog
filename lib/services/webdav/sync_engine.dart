import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../core/utils/app_logger.dart';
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
  final int maxConcurrency;

  WebDavSyncEngine({
    required AgroRepository repo,
    required WebDavClient client,
    String? clientId,
    this.maxConcurrency = 4,
  })  : _repo = repo,
        _client = client,
        _clientId = clientId ?? const Uuid().v4();

  Future<void> _runPooled<T>(
    List<T> items,
    Future<void> Function(T item) task,
  ) async {
    if (items.isEmpty) return;
    final limit = maxConcurrency < 1 ? 1 : maxConcurrency;
    var index = 0;
    Future<void> worker() async {
      while (true) {
        if (index >= items.length) return;
        final current = items[index++];
        await task(current);
      }
    }
    final workers = List.generate(
      limit > items.length ? items.length : limit,
      (_) => worker(),
    );
    await Future.wait(workers);
  }

  void _checkClockSkew(String itemId, int remoteUpdatedAt) {
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final diffMs = remoteUpdatedAt - nowMs;
    if (diffMs > 5 * 60 * 1000) {
      AppLogger.instance.warn(
        'WebDAVSync',
        '检测到远端记录时钟超前 (>5 分钟): id=$itemId, aheadSec=${(diffMs / 1000).round()}',
      );
    }
  }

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

        final stateRemoteUpdatedAt = (state?['remote_updated_at'] as int?) ?? 0;
        final remoteChanged = state == null ||
            (remoteInfo.etag.isNotEmpty
                ? remoteInfo.etag != state['remote_etag']
                : (remoteInfo.lastModified == null ||
                    remoteInfo.lastModified!.toUtc().millisecondsSinceEpoch >
                        stateRemoteUpdatedAt));
        final localChanged = localEntity != null &&
            (state == null ||
                localEntity.updatedAt > (state['local_updated_at'] as int));

        if (localEntity == null) {
          // New on remote -> download
          try {
            final text = await _client.getText('items/$id.json');
            final decoded = jsonDecode(text);
            if (decoded is! Map<String, dynamic>) {
              AppLogger.instance.warn('WebDAVSync', '跳过损坏的远端记录: $id');
              continue;
            }
            await _repo.upsertFromSyncJson(decoded);
            final remoteUpdatedAt = (decoded['updated_at'] as int?) ?? 0;
            await _repo.upsertSyncState(
              itemId: id,
              itemType: (decoded['type_'] as String?) ?? 'unknown',
              remoteEtag: remoteInfo.etag,
              remoteUpdatedAt: remoteUpdatedAt,
              localUpdatedAt: remoteUpdatedAt,
            );
            downloadedItems++;
          } catch (e) {
            AppLogger.instance.warn('WebDAVSync', '下载解析远端记录失败 ($id): $e');
          }
        } else if (remoteChanged && !localChanged) {
          // Updated on remote only -> download
          try {
            final text = await _client.getText('items/$id.json');
            final decoded = jsonDecode(text);
            if (decoded is! Map<String, dynamic>) {
              AppLogger.instance.warn('WebDAVSync', '跳过损坏的远端记录: $id');
              continue;
            }
            await _repo.upsertFromSyncJson(decoded);
            final remoteUpdatedAt = (decoded['updated_at'] as int?) ?? 0;
            await _repo.upsertSyncState(
              itemId: id,
              itemType: localEntity.syncType,
              remoteEtag: remoteInfo.etag,
              remoteUpdatedAt: remoteUpdatedAt,
              localUpdatedAt: remoteUpdatedAt,
            );
            downloadedItems++;
          } catch (e) {
            AppLogger.instance.warn('WebDAVSync', '更新远端记录失败 ($id): $e');
          }
        } else if (remoteChanged && localChanged) {
          // Conflict -> Last-Write-Wins by updated_at
          try {
            final text = await _client.getText('items/$id.json');
            final decoded = jsonDecode(text);
            if (decoded is! Map<String, dynamic>) {
              AppLogger.instance.warn('WebDAVSync', '远端冲突记录损坏，保留本地版本: $id');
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
              conflictsResolved++;
              continue;
            }
            final remoteUpdatedAt = (decoded['updated_at'] as int?) ?? 0;
            _checkClockSkew(id, remoteUpdatedAt);
            if (remoteUpdatedAt > localEntity.updatedAt) {
              await _repo.upsertFromSyncJson(decoded);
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
          } catch (e) {
            AppLogger.instance.warn('WebDAVSync', '冲突处理失败 ($id): $e');
          }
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

      // 2. Upload local items that do not exist on remote yet (pooled concurrency)
      final toUpload = localEntities
          .where((e) => !remoteMap.containsKey(e.id))
          .toList();
      await _runPooled(toUpload, (localEntity) async {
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
      });

      // 3. Sync WebP image resources
      onProgress?.call('正在同步 WebP 图像资源...');
      final imagesDir = await DatabaseHelper.instance.getImagesDir();
      final remoteResources = await _client.listDirectory('resources');
      final remoteResNames = {
        for (final r in remoteResources)
          if (!r.isDirectory) r.name
      };

      final allPhotos = await _repo.getPhotoLogs();
      final activeFilenames = <String>{};
      await _runPooled(allPhotos, (PhotoLog photo) async {
        final safeFilename = p.basename(photo.imageFilename);
        if (safeFilename.isEmpty || safeFilename != photo.imageFilename) {
          AppLogger.instance.warn(
            'WebDAVSync',
            '跳过非法图片文件名: ${photo.imageFilename}',
          );
          return;
        }
        activeFilenames.add(safeFilename);
        final localFile = File(p.join(imagesDir, safeFilename));
        final hasLocal = await localFile.exists();
        final hasRemote = remoteResNames.contains(safeFilename);

        if (hasLocal && !hasRemote) {
          final bytes = await localFile.readAsBytes();
          await _client.putBytes('resources/$safeFilename', bytes);
          uploadedResources++;
        } else if (!hasLocal && hasRemote) {
          final bytes = await _client.getBytes('resources/$safeFilename');
          if (photo.imageHash.isNotEmpty) {
            final digest = sha256.convert(bytes).toString();
            if (digest != photo.imageHash) {
              AppLogger.instance.warn(
                'WebDAVSync',
                '图片 SHA-256 校验失败，已跳过写入: $safeFilename',
              );
              return;
            }
          }
          await localFile.writeAsBytes(bytes, flush: true);
          downloadedResources++;
        }
      });

      // Clean up orphaned resources belonging to soft-deleted photo logs
      final deletedPhotoFilenames = localEntities
          .whereType<PhotoLog>()
          .where((p) => p.deletedAt != null)
          .map((p) => p.imageFilename)
          .toSet();
      for (final orphan in deletedPhotoFilenames) {
        final safeName = p.basename(orphan);
        if (safeName.isEmpty ||
            safeName != orphan ||
            activeFilenames.contains(safeName)) {
          continue;
        }
        final localFile = File(p.join(imagesDir, safeName));
        if (await localFile.exists()) {
          await localFile.delete().catchError((_) => localFile);
        }
        if (remoteResNames.contains(safeName)) {
          await _client.delete('resources/$safeName').catchError((_) {});
          AppLogger.instance.info(
            'WebDAVSync',
            '已清理软删除照片的孤立远端资源: $safeName',
          );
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
