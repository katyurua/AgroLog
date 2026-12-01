/// Base contract for all Joplin-style WebDAV syncable entities.
abstract class SyncEntity {
  String get id;
  int get createdAt; // UTC epoch ms
  int get updatedAt; // UTC epoch ms
  int? get deletedAt; // UTC epoch ms (soft delete tombstone)
  String get syncType;

  Map<String, dynamic> toJson();
}
