import 'models.dart';

List<VectorRegion> traceContours(LabelMap map) {
  final w = map.width, h = map.height;
  final cornerStride = h + 1; // corner y range 0..h
  int cornerKey(int x, int y) => x * cornerStride + y;

  bool same(int x, int y, int lab) {
    if (x < 0 || y < 0 || x >= w || y >= h) return false;
    return map.labels[y * w + x] == lab;
  }

  // edges[label] = list of [ax, ay, bx, by] cell-border segments, clockwise.
  final edgesByLabel = List.generate(map.labelCount, (_) => <List<int>>[]);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final lab = map.labels[y * w + x];
      final e = edgesByLabel[lab];
      if (!same(x, y - 1, lab)) e.add([x, y, x + 1, y]); // top: TL->TR
      if (!same(x + 1, y, lab)) e.add([x + 1, y, x + 1, y + 1]); // right: TR->BR
      if (!same(x, y + 1, lab)) e.add([x + 1, y + 1, x, y + 1]); // bottom: BR->BL
      if (!same(x - 1, y, lab)) e.add([x, y + 1, x, y]); // left: BL->TL
    }
  }

  List<List<Pt>> chain(List<List<int>> edges) {
    final byStart = <int, List<int>>{};
    for (var i = 0; i < edges.length; i++) {
      byStart.putIfAbsent(cornerKey(edges[i][0], edges[i][1]), () => []).add(i);
    }
    final used = List<bool>.filled(edges.length, false);
    final loops = <List<Pt>>[];
    for (var i = 0; i < edges.length; i++) {
      if (used[i]) continue;
      final loop = <Pt>[];
      var cur = i;
      while (cur != -1 && !used[cur]) {
        used[cur] = true;
        final e = edges[cur];
        loop.add(Pt(e[0].toDouble(), e[1].toDouble()));
        final cand = byStart[cornerKey(e[2], e[3])];
        var nxt = -1;
        if (cand != null) {
          for (final c in cand) {
            if (!used[c]) {
              nxt = c;
              break;
            }
          }
        }
        cur = nxt;
      }

      // Remove collinear consecutive points
      if (loop.length >= 3) {
        final simplified = <Pt>[];
        for (var j = 0; j < loop.length; j++) {
          final prev = loop[(j - 1 + loop.length) % loop.length];
          final curr = loop[j];
          final next = loop[(j + 1) % loop.length];
          // Check if curr is collinear with prev and next
          final dx1 = curr.x - prev.x;
          final dy1 = curr.y - prev.y;
          final dx2 = next.x - curr.x;
          final dy2 = next.y - curr.y;
          // If direction changes (cross product != 0), keep the point
          if (dx1 * dy2 - dy1 * dx2 != 0) {
            simplified.add(curr);
          }
        }
        if (simplified.length >= 3) loops.add(simplified);
      }
    }
    return loops;
  }

  final regions = <VectorRegion>[];
  for (var lab = 0; lab < map.labelCount; lab++) {
    regions.add(VectorRegion(
        map.labelColor[lab], map.labelArea[lab], chain(edgesByLabel[lab])));
  }
  return regions;
}
