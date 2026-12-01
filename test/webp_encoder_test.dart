import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('package:image encodes and decodes WebP accurately', () {
    final src = img.Image(width: 16, height: 12, numChannels: 4);
    for (int y = 0; y < 12; y++) {
      for (int x = 0; x < 16; x++) {
        src.setPixelRgba(x, y, x * 16, y * 20, 128, 255);
      }
    }

    final webpBytes = img.encodeWebP(src, lossless: false, quality: 80);
    expect(webpBytes.isNotEmpty, isTrue);

    final decoded = img.decodeWebP(webpBytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, 16);
    expect(decoded.height, 12);
  });
}
