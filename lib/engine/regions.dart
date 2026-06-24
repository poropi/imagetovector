import 'dart:typed_data';
import 'models.dart';

LabelMap labelRegions(IndexedImage img) {
  final w = img.width, h = img.height;
  final labels = Int32List(w * h)..fillRange(0, w * h, -1);
  final colorList = <int>[];
  final areaList = <int>[];
  final stack = <int>[];
  var next = 0;

  for (var s = 0; s < w * h; s++) {
    if (labels[s] != -1) continue;
    final idx = img.indices[s];
    labels[s] = next;
    stack
      ..clear()
      ..add(s);
    var area = 0;
    while (stack.isNotEmpty) {
      final p = stack.removeLast();
      area++;
      final x = p % w, y = p ~/ w;
      if (x > 0) {
        final q = p - 1;
        if (labels[q] == -1 && img.indices[q] == idx) {
          labels[q] = next;
          stack.add(q);
        }
      }
      if (x < w - 1) {
        final q = p + 1;
        if (labels[q] == -1 && img.indices[q] == idx) {
          labels[q] = next;
          stack.add(q);
        }
      }
      if (y > 0) {
        final q = p - w;
        if (labels[q] == -1 && img.indices[q] == idx) {
          labels[q] = next;
          stack.add(q);
        }
      }
      if (y < h - 1) {
        final q = p + w;
        if (labels[q] == -1 && img.indices[q] == idx) {
          labels[q] = next;
          stack.add(q);
        }
      }
    }
    colorList.add(img.palette[idx]);
    areaList.add(area);
    next++;
  }

  return LabelMap(w, h, labels, next, colorList, areaList);
}
