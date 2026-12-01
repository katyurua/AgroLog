import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../core/utils/app_logger.dart';
import '../core/utils/webp_encoder.dart';
import '../data/db/database_helper.dart';

class ProcessedImageResult {
  final String filename;
  final String localPath;
  final String sha256Hash;
  final int width;
  final int height;
  final int sizeBytes;

  const ProcessedImageResult({
    required this.filename,
    required this.localPath,
    required this.sha256Hash,
    required this.width,
    required this.height,
    required this.sizeBytes,
  });
}

/// Non-blocking image downscaling & WebP conversion service.
class ImageService {
  ImageService._();

  static const _uuid = Uuid();

  /// Downscales [sourcePath] to fit within [maxDimension] x [maxDimension],
  /// encodes as WebP with [quality] (1..100), and saves into the app images directory.
  /// Runs completely off the UI thread so scrolling/interaction never blocks.
  static Future<ProcessedImageResult> processAndSaveWebp({
    required String sourcePath,
    int maxDimension = 1600,
    int quality = 80,
  }) async {
    final sw = Stopwatch()..start();
    final imagesDir = await DatabaseHelper.instance.getImagesDir();
    final filename = '${_uuid.v4()}.webp';
    final targetPath = p.join(imagesDir, filename);

    AppLogger.instance.info(
      'ImageService',
      '开始处理图片: $sourcePath -> maxDim=$maxDimension, quality=$quality',
    );

    // Use native flutter_image_compress on Android/iOS/macOS
    if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
      final compressedBytes = await FlutterImageCompress.compressWithFile(
        sourcePath,
        minWidth: maxDimension,
        minHeight: maxDimension,
        quality: quality.clamp(10, 100),
        format: CompressFormat.webp,
        keepExif: false,
      );
      if (compressedBytes != null && compressedBytes.isNotEmpty) {
        await File(targetPath).writeAsBytes(compressedBytes, flush: true);
        final meta = await Isolate.run(() {
          final decoded = img.decodeWebP(compressedBytes);
          final hash = sha256.convert(compressedBytes).toString();
          return (
            w: decoded?.width ?? 0,
            h: decoded?.height ?? 0,
            hash: hash,
          );
        });
        sw.stop();
        AppLogger.instance.info(
          'ImageService',
          '原生 WebP 压缩完成: $filename (${meta.w}x${meta.h}, ${compressedBytes.length} bytes, ${sw.elapsedMilliseconds}ms)',
        );
        return ProcessedImageResult(
          filename: filename,
          localPath: targetPath,
          sha256Hash: meta.hash,
          width: meta.w,
          height: meta.h,
          sizeBytes: compressedBytes.length,
        );
      }
    }

    // Desktop (Windows/Linux) or fallback: process in a background Isolate
    final sourceBytes = await File(sourcePath).readAsBytes();
    final result = await Isolate.run(() {
      final decoded = img.decodeImage(sourceBytes);
      if (decoded == null) {
        throw StateError('无法解码图像文件: $sourcePath');
      }
      final oriented = img.bakeOrientation(decoded);
      final resized = _downscaleIfNeeded(oriented, maxDimension);
      final webpBytes = PureDartWebpEncoder.encodeRgbaImage(resized);
      final hash = sha256.convert(webpBytes).toString();
      return (
        bytes: webpBytes,
        w: resized.width,
        h: resized.height,
        hash: hash,
      );
    });

    await File(targetPath).writeAsBytes(result.bytes, flush: true);
    sw.stop();
    AppLogger.instance.info(
      'ImageService',
      '桌面端 WebP 编码完成: $filename (${result.w}x${result.h}, ${result.bytes.length} bytes, ${sw.elapsedMilliseconds}ms)',
    );
    return ProcessedImageResult(
      filename: filename,
      localPath: targetPath,
      sha256Hash: result.hash,
      width: result.w,
      height: result.h,
      sizeBytes: result.bytes.length,
    );
  }

  static img.Image _downscaleIfNeeded(img.Image src, int maxDim) {
    if (src.width <= maxDim && src.height <= maxDim) {
      return src;
    }
    if (src.width >= src.height) {
      return img.copyResize(src,
          width: maxDim, interpolation: img.Interpolation.linear);
    } else {
      return img.copyResize(src,
          height: maxDim, interpolation: img.Interpolation.linear);
    }
  }

  static Future<String> resolveLocalImagePath(String filename) async {
    final dir = await DatabaseHelper.instance.getImagesDir();
    return p.join(dir, filename);
  }
}
