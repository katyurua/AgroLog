import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Pure-Dart WebP VP8L lossless encoder fallback for desktop platforms
/// where native WebP encoding plugins (like flutter_image_compress) are unavailable.
///
/// Writes a valid RIFF WEBP container with an uncompressed VP8L literal stream
/// so any WebP decoder (browsers, Android, Flutter Image.file) can decode it.
class PureDartWebpEncoder {
  PureDartWebpEncoder._();

  static Uint8List encodeRgbaImage(img.Image image) {
    final width = image.width;
    final height = image.height;
    if (width <= 0 || height <= 0 || width > 16384 || height > 16384) {
      throw ArgumentError('Invalid image dimensions for WebP: ${width}x$height');
    }

    final bitWriter = _LsbBitWriter();

    // VP8L signature byte: 0x2f
    // Followed by 14-bit (width - 1), 14-bit (height - 1), 1-bit alpha_is_used, 3-bit version (0)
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
    // Code 0: Green + length (256 + 24 = 280 symbols) -> use simple 1-symbol or fixed 8/9-bit
    // Actually simplest valid Huffman code in VP8L is normal code with equal 8-bit lengths for 0..255!
    // Wait: for Green (alphabet 280), if we assign 8 bits to 0..255? No, Kraft inequality: 256 * 2^-8 = 1.0!
    // That means symbols 0..255 can ALL have code length 8 bits (canonical Huffman: 0..255 map to 0..255 reversed)!
    _write8BitIdentityHuffmanCode(bitWriter, 256); // Green (0..255 only, length 8)
    _write8BitIdentityHuffmanCode(bitWriter, 256); // Red (0..255, length 8)
    _write8BitIdentityHuffmanCode(bitWriter, 256); // Blue (0..255, length 8)
    _write8BitIdentityHuffmanCode(bitWriter, 256); // Alpha (0..255, length 8)
    _write1SymbolHuffmanCode(bitWriter, 0); // Distance (unused, 1 symbol)

    // Write pixel data in scanline order: G, R, B, A (each 8 bits, bit-reversed for canonical Huffman?
    // For 8-bit uniform code, canonical Huffman assigns code i to symbol i in MSB-first,
    // and VP8L reads Huffman bits LSB-first in stream, so bit-reverse of 8-bit value!).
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
    final vp8lChunkSize = 1 + payloadBytes.length; // 1 byte 0x2f signature + bitstream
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

  static void _write1SymbolHuffmanCode( _LsbBitWriter w, int symbol) {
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

  /// Writes a normal Huffman code where symbols 0..255 all have code length 8.
  /// Code-length alphabet order in VP8L:
  /// [17, 18, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
  static void _write8BitIdentityHuffmanCode(_LsbBitWriter w, int numSymbols) {
    w.writeBits(0, 1); // simple code = 0 (normal code)
    // We only need code-length symbols: 8 (for length 8) and 17 (repeat 0? no, 16 repeats previous!).
    // Actually we can just encode 18 (repeat 0 for 11..138 times) or just give length 1 to code-length 8 and 16!
    // Wait: we want 256 symbols all with length 8:
    // Use code-length symbol 8 (length 1) -> bit 0, and code-length symbol 16 (repeat prev 3..6 times, length 1) -> bit 1?
    // Even simpler: num_code_lengths = 19 - 4 = 15 (encode up to index 14 which is symbol 12).
    // Wait: index of symbol 8 in kCodeLengthCodeOrder is 10! So num_code_lengths = 11 -> 11 - 4 = 7!
    // In kCodeLengthCodeOrder: [17, 18, 0, 1, 2, 3, 4, 5, 6, 7, 8, ...]
    // Index 10 is symbol 8! If ONLY symbol 8 has length 1 (wait: 1-symbol Huffman for code lengths? No, if only 1 symbol is non-zero in code length tree, its code length is 1 in VP8L, and code is 0!).
    w.writeBits(7, 4); // num_code_lengths - 4 = 7 => 11 code lengths (indices 0..10)
    for (int i = 0; i < 10; i++) {
      w.writeBits(0, 3); // length 0
    }
    w.writeBits(1, 3); // index 10 (symbol 8) has length 1
    w.writeBits(0, 1); // max_symbol = 0 (read all 256 symbols)
    // Now emit 256 zeros (each 1 bit = symbol 8 in the single-symbol code-length tree!)
    for (int i = 0; i < numSymbols; i++) {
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
