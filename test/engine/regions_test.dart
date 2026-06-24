import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/regions.dart';

IndexedImage _img(int w, int h, List<int> idx, List<int> palette) =>
    IndexedImage(w, h, Uint8List.fromList(idx), palette);

void main() {
  test('uniform image yields one label', () {
    final img = _img(2, 2, [0, 0, 0, 0], [0xFFFFFFFF]);
    final m = labelRegions(img);
    expect(m.labelCount, 1);
    expect(m.labelArea[0], 4);
    expect(m.labelColor[0], 0xFFFFFFFF);
  });

  test('two diagonal-only touching same-index pixels are separate (4-conn)', () {
    // index layout:
    // 1 0
    // 0 1   -> the two 1s touch only diagonally => 2 separate regions
    final img = _img(2, 2, [1, 0, 0, 1], [0xFFFFFFFF, 0xFF000000]);
    final m = labelRegions(img);
    expect(m.labelCount, 4); // two single "1" regions + two single "0" regions
  });

  test('areas sum to pixel count', () {
    final img = _img(3, 1, [0, 1, 1], [0xFFFFFFFF, 0xFF000000]);
    final m = labelRegions(img);
    expect(m.labelArea.reduce((a, b) => a + b), 3);
  });
}
