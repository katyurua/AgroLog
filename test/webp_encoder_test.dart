import 'package:agro_log/core/utils/webp_encoder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('PureDartWebpEncoder produces valid WebP decodable by image package', () {
    final src = img.Image(width: 4, height: 3, numChannels: 4);
    src.setPixelRgba(0, 0, 255, 0, 0, 255);
    src.setPixelRgba(1, 0, 0, 255, 0, 255);
    src.setPixelRgba(2, 1, 0, 0, 255, 255);
    src.setPixelRgba(3, 2, 120, 200, 50, 255);

    final webpBytes = PureDartWebpEncoder.encodeRgbaImage(src);
    final decoded = img.decodeWebP(webpBytes);

    expect(decoded, isNotNull);
    expect(decoded!.width, 4);
    expect(decoded.height, 3);
    expect(decoded.getPixel(0, 0).r.toInt(), 255);
    expect(decoded.getPixel(1, 0).g.toInt(), 255);
    expect(decoded.getPixel(2, 1).b.toInt(), 255);
    expect(decoded.getPixel(3, 2).r.toInt(), 120);
    expect(decoded.getPixel(3, 2).g.toInt(), 200);
    expect(decoded.getPixel(3, 2).b.toInt(), 50);
  });
}
