// test/engine/vectorizer_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/vectorizer.dart';

void main() {
  test('line mode produces an svg containing a black path', () {
    // 2x2: top-left black, rest white
    final px = Uint32List.fromList([
      0xFF000000, 0xFFFFFFFF,
      0xFFFFFFFF, 0xFFFFFFFF,
    ]);
    final img = RasterImage(2, 2, px);
    const params = VectorizeParams(
      mode: VectorMode.line, threshold: 128, smoothness: 0, minRegionSize: 1,
    );
    final result = vectorize(img, params);
    expect(result.svg, contains('<svg'));
    expect(result.svg, contains('#000000'));
    expect(result.svg, isNot(contains('#ffffff'))); // white bg dropped
    expect(result.pathCount, 1);
  });

  test('color mode emits multiple colored paths', () {
    final px = Uint32List.fromList([
      0xFFFF0000, 0xFF0000FF,
      0xFFFF0000, 0xFF0000FF,
    ]);
    final img = RasterImage(2, 2, px);
    const params = VectorizeParams(
      mode: VectorMode.color, colorCount: 2, smoothness: 0, minRegionSize: 1,
    );
    final result = vectorize(img, params);
    expect(result.pathCount, greaterThanOrEqualTo(2));
  });
}
