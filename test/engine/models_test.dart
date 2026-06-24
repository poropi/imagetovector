import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';

void main() {
  test('RasterImage.colorAt reads row-major pixels', () {
    final px = Uint32List.fromList([0xFF000000, 0xFFFFFFFF, 0xFFFF0000, 0xFF00FF00]);
    final img = RasterImage(2, 2, px);
    expect(img.colorAt(0, 0), 0xFF000000);
    expect(img.colorAt(1, 0), 0xFFFFFFFF);
    expect(img.colorAt(0, 1), 0xFFFF0000);
    expect(img.colorAt(1, 1), 0xFF00FF00);
  });

  test('VectorizeParams.copyWith overrides only given fields', () {
    const p = VectorizeParams(
      mode: VectorMode.color, colorCount: 8, threshold: 128,
      smoothness: 1.0, minRegionSize: 4,
    );
    final q = p.copyWith(colorCount: 16);
    expect(q.colorCount, 16);
    expect(q.mode, VectorMode.color);
    expect(q.threshold, 128);
  });
}
