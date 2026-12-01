import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Pure-Dart WebP VP8L lossless encoder for desktop platforms
/// where native WebP encoding plugins (like flutter_image_compress) are unavailable.
///
/// Writes a spec-compliant RIFF WEBP container with a VP8L literal stream.
class PureDartWebpEncoder {
  PureDartWebpEncoder._();

  static Uint8List encodeRgbaImage(img.Image image) {
    final width = image.width;
    final height = image.height;
    if (width <= 0 || height <= 0 || width > 16384 || height > 16384) {
      throw ArgumentError('Invalid image dimensions for WebP: ${width}x$height');
    }

    final bitWriter = _LsbBitWriter();

    // VP8L header after 0x2f signature:
    // 14-bit (width - 1), 14-bit (height - 1), 1-bit alpha_is_used, 3-bit version (0)
    bitWriter.writeBits(width - 1, 14);
    bitWriter.writeBits(height - 1, 14);
    bitWriter.writeBits(1, 1); // alpha_is_used = 1
    bitWriter.writeBits(0, 3); // version = 0

    // No transforms (1 bit = 0)
    bitWriter.writeBits(0, 1);

    // No color cache (1 bit = 0)
    bitWriter.writeBits(0, 1);

    // Single Huffman meta-prefix code (1 bit = 0)
    bitWriter.writeBits(0, 1);

    // 5 Huffman prefix codes:
    // Code 0: Green + length (alphabet size 280: 256 literals + 24 length codes)
    _write8BitIdentityHuffmanCode(bitWriter, totalAlphabet: 280);
    // Code 1: Red (alphabet size 256)
    _write8BitIdentityHuffmanCode(bitWriter, totalAlphabet: 256);
    // Code 2: Blue (alphabet size 256)
    _write8BitIdentityHuffmanCode(bitWriter, totalAlphabet: 256);
    // Code 3: Alpha (alphabet size 256)
    _write8BitIdentityHuffmanCode(bitWriter, totalAlphabet: 256);
    // Code 4: Distance (unused, 1 symbol = 0)
    _write1SymbolHuffmanCode(bitWriter, 0);

    // Pixel data in scanline order: G, R, B, A
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final pixel = image.getPixel(x, y);
        final g = pixel.g.toInt().clamp(0, 255);
        final r = pixel.r.toInt().clamp(0, 255);
        final b = pixel.b.toInt().clamp(0, 255);
        final a = pixel.a.toInt().clamp(0, 255);
        bitWriter.writeBits(_reverse8(g), 8);
        bitWriter.writeBits(_reverse8(r), 8);
        bitWriter.writeBits(_reverse8(b), 8);
        bitWriter.writeBits(_reverse8(a), 8);
      }
    }

    final payloadBytes = bitWriter.toBytes();
    final vp8lChunkSize = 1 + payloadBytes.length; // 0x2f + bitstream
    final paddedChunkSize = vp8lChunkSize + (vp8lChunkSize.isOdd ? 1 : 0);
    final riffSize = 4 + 8 + paddedChunkSize; // 'WEBP' + 'VP8L' + size + data

    final out = BytesBuilder(copy: false);
    out.add('RIFF'.codeUnits);
    out.add(_uint32Le(riffSize));
    out.add('WEBP'.codeUnits);
    out.add('VP8L'.codeUnits);
    out.add(_uint32Le(vp8lChunkSize));
    out.addByte(0x2f);
    out.add(payloadBytes);
    if (vp8lChunkSize.isOdd) {
      out.addByte(0x00);
    }
    return out.toBytes();
  }

  static void _write1SymbolHuffmanCode(_LsbBitWriter w, int symbol) {
    w.writeBits(1, 1); // simple code = 1
    w.writeBits(0, 1); // num_symbols - 1 = 0 (1 symbol)
    if (symbol <= 1) {
      w.writeBits(0, 1); // is_first_8bits = 0
      w.writeBits(symbol, 1);
    } else {
      w.writeBits(1, 1); // is_first_8bits = 1
      w.writeBits(symbol, 8);
    }
  }

  /// Writes a normal Huffman code where symbols 0..255 all have code length 8,
  /// and any remaining symbols (256..totalAlphabet-1) have code length 0.
  ///
  /// Uses two non-zero code-length symbols (0 and 8, both with length 1)
  /// so the code-length Huffman tree is a valid 2-leaf canonical tree:
  /// - symbol 0 -> bit 0
  /// - symbol 8 -> bit 1
  static void _write8BitIdentityHuffmanCode(
    _LsbBitWriter w, {
    required int totalAlphabet,
  }) {
    w.writeBits(0, 1); // simple code = 0 (normal code)

    // kCodeLengthCodeOrder = [17, 18, 0, 1, 2, 3, 4, 5, 6, 7, 8, ...]
    // Index 2 is symbol 0, index 10 is symbol 8.
    // num_code_lengths = 11 -> write (11 - 4) = 7 in 4 bits.
    w.writeBits(7, 4);
    for (int i = 0; i < 11; i++) {
      if (i == 2 || i == 10) {
        w.writeBits(1, 3); // symbol 0 and symbol 8 each have code length 1
      } else {
        w.writeBits(0, 3);
      }
    }

    // max_symbol_flag = 0 -> read all totalAlphabet symbols
    w.writeBits(0, 1);

    // Emit code length 8 (bit 1) for symbols 0..255
    for (int i = 0; i < 256; i++) {
      w.writeBits(1, 1);
    }
    // Emit code length 0 (bit 0) for symbols 256..totalAlphabet-1
    for (int i = 256; i < totalAlphabet; i++) {
      w.writeBits(0, 1);
    }
  }

  static int _reverse8(int v) {
    int r = 0;
    for (int i = 0; i < 8; i++) {
      r = (r << 1) | ((v >> i) & 1);
    }
    return r;
  }

  static Uint8List _uint32Le(int v) {
    return Uint8List.fromList([
      v & 0xff,
      (v >> 8) & 0xff,
      (v >> 16) & 0xff,
      (v >> 24) & 0xff,
    ]);
  }
}

class _LsbBitWriter {
  final BytesBuilder _bytes = BytesBuilder(copy: false);
  int _buffer = 0;
  int _bitCount = 0;

  void writeBits(int value, int count) {
    _buffer |= (value & ((1 << count) - 1)) << _bitCount;
    _bitCount += count;
    while (_bitCount >= 8) {
      _bytes.addByte(_buffer & 0xff);
      _buffer >>= 8;
      _bitCount -= 8;
    }
  }

  Uint8List toBytes() {
    if (_bitCount > 0) {
      _bytes.addByte(_buffer & 0xff);
      _buffer = 0;
      _bitCount = 0;
    }
    return _bytes.toBytes();
  }
}
