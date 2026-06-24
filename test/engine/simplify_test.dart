// test/engine/simplify_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/simplify.dart';

void main() {
  test('collinear midpoints are removed', () {
    // A straight top edge with a redundant midpoint at (1,0).
    final loop = [
      const Pt(0, 0), const Pt(1, 0), const Pt(2, 0),
      const Pt(2, 2), const Pt(0, 2),
    ];
    final out = simplifyRegions([VectorRegion(0xFF000000, 4, [loop])], 0.5);
    final simplified = out.single.loops.single;
    final hasMid = simplified.any((p) => p.x == 1 && p.y == 0);
    expect(hasMid, isFalse);
    expect(simplified.length, lessThan(loop.length));
  });

  test('epsilon <= 0 returns input unchanged', () {
    final loop = [const Pt(0, 0), const Pt(1, 0), const Pt(1, 1), const Pt(0, 1)];
    final out = simplifyRegions([VectorRegion(0xFF000000, 1, [loop])], 0);
    expect(out.single.loops.single.length, 4);
  });
}
