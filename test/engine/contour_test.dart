import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/contour.dart';

LabelMap _single() {
  // 1x1 image, single label
  return LabelMap(1, 1, Int32List.fromList([0]), 1, [0xFF000000], [1]);
}

void main() {
  test('single pixel traces a unit square loop', () {
    final regions = traceContours(_single());
    expect(regions.length, 1);
    final loops = regions[0].loops;
    expect(loops.length, 1);
    final loop = loops[0];
    expect(loop.length, 4);
    final corners = loop.map((p) => '${p.x},${p.y}').toSet();
    expect(corners, {'0.0,0.0', '1.0,0.0', '1.0,1.0', '0.0,1.0'});
  });

  test('2x1 region traces outer rectangle with 4 distinct corners', () {
    final m = LabelMap(2, 1, Int32List.fromList([0, 0]), 1, [0xFF000000], [2]);
    final regions = traceContours(m);
    final loop = regions[0].loops.single;
    expect(loop.length, 4);
    final corners = loop.map((p) => '${p.x},${p.y}').toSet();
    expect(corners, {'0.0,0.0', '2.0,0.0', '2.0,1.0', '0.0,1.0'});
  });
}
