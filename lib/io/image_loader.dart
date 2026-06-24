// lib/io/image_loader.dart
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../engine/models.dart';

RasterImage _fromImage(img.Image im) {
  final w = im.width, h = im.height;
  final px = Uint32List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = im.getPixel(x, y);
      px[y * w + x] = (0xFF << 24) |
          (p.r.toInt() << 16) |
          (p.g.toInt() << 8) |
          p.b.toInt();
    }
  }
  return RasterImage(w, h, px);
}

RasterImage loadRasterImage(Uint8List bytes) {
  final img.Image decoded;
  try {
    final d = img.decodeImage(bytes);
    if (d == null) throw const FormatException('Unsupported or corrupt image');
    decoded = d;
  } catch (e) {
    if (e is FormatException) rethrow;
    throw FormatException('Unsupported or corrupt image: $e');
  }
  return _fromImage(decoded);
}

/// Encodes a [RasterImage] to PNG bytes using the `image` package.
Uint8List encodePng(RasterImage r) {
  final im = img.Image(width: r.width, height: r.height);
  for (var y = 0; y < r.height; y++) {
    for (var x = 0; x < r.width; x++) {
      final c = r.colorAt(x, y);
      im.setPixelRgb(x, y, (c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF);
    }
  }
  return Uint8List.fromList(img.encodePng(im));
}

RasterImage downscale(RasterImage src, int maxDim) {
  if (src.width <= maxDim && src.height <= maxDim) return src;
  final scale = maxDim / (src.width > src.height ? src.width : src.height);
  final nw = (src.width * scale).floor().clamp(1, src.width);
  final nh = (src.height * scale).floor().clamp(1, src.height);
  final out = Uint32List(nw * nh);
  for (var y = 0; y < nh; y++) {
    final sy = (y / scale).floor().clamp(0, src.height - 1);
    for (var x = 0; x < nw; x++) {
      final sx = (x / scale).floor().clamp(0, src.width - 1);
      out[y * nw + x] = src.pixels[sy * src.width + sx];
    }
  }
  return RasterImage(nw, nh, out);
}
