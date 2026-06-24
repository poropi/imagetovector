// test/engine/svg_builder_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/svg_builder.dart';

void main() {
  final square = [
    const Pt(0, 0), const Pt(1, 0), const Pt(1, 1), const Pt(0, 1),
  ];

  test('emits an svg root with width/height and a path', () {
    final svg = buildSvg(
      width: 1, height: 1,
      regions: [VectorRegion(0xFF000000, 1, [square])],
    );
    expect(svg, contains('<svg'));
    expect(svg, contains('width="1"'));
    expect(svg, contains('height="1"'));
    expect(svg, contains('fill="#000000"'));
    expect(svg, contains('M0 0L1 0L1 1L0 1Z'));
    expect(svg.trim().endsWith('</svg>'), isTrue);
  });

  test('skipColorArgb omits matching regions', () {
    final svg = buildSvg(
      width: 1, height: 1,
      regions: [
        VectorRegion(0xFFFFFFFF, 4, [square]),
        VectorRegion(0xFF000000, 1, [square]),
      ],
      skipColorArgb: 0xFFFFFFFF,
    );
    expect(svg, isNot(contains('#ffffff')));
    expect(svg, contains('#000000'));
  });
}
