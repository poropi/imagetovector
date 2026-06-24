import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/runner.dart';

void main() {
  test('vectorizeAsync returns a result off the main isolate', () async {
    final px = Uint32List.fromList([0xFF000000, 0xFFFFFFFF]);
    final img = RasterImage(2, 1, px);
    const params = VectorizeParams(
        mode: VectorMode.line, threshold: 128, minRegionSize: 1);
    final result = await vectorizeAsync(img, params);
    expect(result.svg, contains('<svg'));
    expect(result.pathCount, 1);
  });
}
