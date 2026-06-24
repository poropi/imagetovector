// lib/engine/quantize.dart
import 'dart:typed_data';
import 'models.dart';

int _chan(int argb, int ch) {
  switch (ch) {
    case 0:
      return (argb >> 16) & 0xFF; // R
    case 1:
      return (argb >> 8) & 0xFF; // G
    default:
      return argb & 0xFF; // B
  }
}

int _luminance(int argb) {
  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  return (0.299 * r + 0.587 * g + 0.114 * b).round();
}

int _avg(List<int> box) {
  var r = 0, g = 0, b = 0;
  for (final c in box) {
    r += (c >> 16) & 0xFF;
    g += (c >> 8) & 0xFF;
    b += c & 0xFF;
  }
  final n = box.length;
  return 0xFF000000 | ((r ~/ n) << 16) | ((g ~/ n) << 8) | (b ~/ n);
}

int _nearest(List<int> palette, int argb) {
  final r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
  var best = 0, bestD = 1 << 30;
  for (var i = 0; i < palette.length; i++) {
    final p = palette[i];
    final dr = r - ((p >> 16) & 0xFF);
    final dg = g - ((p >> 8) & 0xFF);
    final db = b - (p & 0xFF);
    final d = dr * dr + dg * dg + db * db;
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

IndexedImage thresholdMono(RasterImage img, int threshold) {
  final n = img.width * img.height;
  final indices = Uint8List(n);
  for (var i = 0; i < n; i++) {
    indices[i] = _luminance(img.pixels[i]) < threshold ? 1 : 0;
  }
  return IndexedImage(img.width, img.height, indices, [0xFFFFFFFF, 0xFF000000]);
}

IndexedImage quantizeColors(RasterImage img, int colorCount) {
  final n = img.width * img.height;
  final colors = List<int>.generate(n, (i) => img.pixels[i] | 0xFF000000);
  var boxes = <List<int>>[colors];

  while (boxes.length < colorCount) {
    var bi = -1, bestRange = -1, bestCh = 0;
    for (var i = 0; i < boxes.length; i++) {
      final box = boxes[i];
      if (box.length < 2) continue;
      for (var ch = 0; ch < 3; ch++) {
        var mn = 255, mx = 0;
        for (final c in box) {
          final v = _chan(c, ch);
          if (v < mn) mn = v;
          if (v > mx) mx = v;
        }
        final range = mx - mn;
        if (range > bestRange) {
          bestRange = range;
          bi = i;
          bestCh = ch;
        }
      }
    }
    if (bi < 0 || bestRange <= 0) break; // cannot split further
    final box = boxes[bi];
    box.sort((a, c) => _chan(a, bestCh) - _chan(c, bestCh));
    final mid = box.length ~/ 2;
    boxes[bi] = box.sublist(0, mid);
    boxes.add(box.sublist(mid));
  }

  final palette = boxes.map(_avg).toList();
  final indices = Uint8List(n);
  for (var i = 0; i < n; i++) {
    indices[i] = _nearest(palette, img.pixels[i] | 0xFF000000);
  }
  return IndexedImage(img.width, img.height, indices, palette);
}
