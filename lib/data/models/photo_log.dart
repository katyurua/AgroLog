import 'dart:convert';
import 'sync_entity.dart';

/// 图像日志 (Photo Log with WebP image, tags, and backdate support)
class PhotoLog implements SyncEntity {
  @override
  final String id;
  final String? plantId; // 可选关联植物
  final int loggedAt; // 日志日期 (默认今天，可手动修改补录)
  final String caption; // 文字说明
  final List<String> tags; // 标签，例如 ['落叶', '病虫害', '开花']
  final String imageFilename; // 本地及 WebDAV resources/ 下的 .webp 文件名
  final String imageHash; // SHA-256 校验值
  final int imageWidth;
  final int imageHeight;
  @override
  final int createdAt;
  @override
  final int updatedAt;
  @override
  final int? deletedAt;

  const PhotoLog({
    required this.id,
    this.plantId,
    required this.loggedAt,
    required this.caption,
    this.tags = const [],
    required this.imageFilename,
    this.imageHash = '',
    this.imageWidth = 0,
    this.imageHeight = 0,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  @override
  String get syncType => 'photo_log';

  static const Object _unset = Object();

  PhotoLog copyWith({
    Object? plantId = _unset,
    int? loggedAt,
    String? caption,
    List<String>? tags,
    String? imageFilename,
    String? imageHash,
    int? imageWidth,
    int? imageHeight,
    int? updatedAt,
    Object? deletedAt = _unset,
  }) {
    return PhotoLog(
      id: id,
      plantId: identical(plantId, _unset) ? this.plantId : plantId as String?,
      loggedAt: loggedAt ?? this.loggedAt,
      caption: caption ?? this.caption,
      tags: tags ?? this.tags,
      imageFilename: imageFilename ?? this.imageFilename,
      imageHash: imageHash ?? this.imageHash,
      imageWidth: imageWidth ?? this.imageWidth,
      imageHeight: imageHeight ?? this.imageHeight,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, _unset)
          ? this.deletedAt
          : deletedAt as int?,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'plant_id': plantId,
        'logged_at': loggedAt,
        'caption': caption,
        'tags_json': jsonEncode(tags),
        'image_filename': imageFilename,
        'image_hash': imageHash,
        'image_width': imageWidth,
        'image_height': imageHeight,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  factory PhotoLog.fromDbMap(Map<String, dynamic> map) {
    final rawTags = map['tags_json'] as String? ?? '[]';
    final decodedTags = <String>[];
    try {
      final rawObj = jsonDecode(rawTags);
      if (rawObj is List) {
        decodedTags.addAll(rawObj.map((e) => e.toString()));
      }
    } catch (_) {}
    return PhotoLog(
      id: map['id'] as String,
      plantId: map['plant_id'] as String?,
      loggedAt: map['logged_at'] as int,
      caption: map['caption'] as String? ?? '',
      tags: decodedTags,
      imageFilename: map['image_filename'] as String,
      imageHash: map['image_hash'] as String? ?? '',
      imageWidth: map['image_width'] as int? ?? 0,
      imageHeight: map['image_height'] as int? ?? 0,
      createdAt: map['created_at'] as int,
      updatedAt: map['updated_at'] as int,
      deletedAt: map['deleted_at'] as int?,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
        'type_': syncType,
        ...toDbMap(),
      };

  factory PhotoLog.fromJson(Map<String, dynamic> json) =>
      PhotoLog.fromDbMap(json);
}
