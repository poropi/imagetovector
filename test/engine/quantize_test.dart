// test/engine/quantize_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/quantize.dart';

void main() {
  test('thresholdMono assigns dark pixels to index 1, light to 0', () {
    final px = Uint32List.fromList([0xFF000000, 0xFFFFFFFF]); // black, white
    final img = RasterImage(2, 1, px);
    final out = thresholdMono(img, 128);
    expect(out.indices[0], 1); // black -> idx 1
    expect(out.indices[1], 0); // white -> idx 0
    expect(out.palette, [0xFFFFFFFF, 0xFF000000]);
  });

  test('quantizeColors with 2 colors separates red and blue', () {
    final px = Uint32List.fromList([
      0xFFFF0000, 0xFFFF0000, 0xFF0000FF, 0xFF0000FF,
    ]);
    final img = RasterImage(2, 2, px);
    final out = quantizeColors(img, 2);
    expect(out.palette.length, 2);
    // The two reds share one index, the two blues another.
    expect(out.indices[0], out.indices[1]);
    expect(out.indices[2], out.indices[3]);
    expect(out.indices[0] == out.indices[2], isFalse);
  });

  test('quantizeColors tolerates fewer unique colors than requested', () {
    final px = Uint32List.fromList([0xFF101010, 0xFF101010]);
    final img = RasterImage(2, 1, px);
    final out = quantizeColors(img, 8);
    expect(out.palette.isNotEmpty, isTrue);
    expect(out.indices[0], out.indices[1]);
  });
}
