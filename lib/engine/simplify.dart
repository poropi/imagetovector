// lib/engine/simplify.dart
import 'dart:math' as math;
import 'models.dart';

double _perp(Pt p, Pt a, Pt b) {
  final dx = b.x - a.x, dy = b.y - a.y;
  final len = math.sqrt(dx * dx + dy * dy);
  if (len == 0) {
    final ex = p.x - a.x, ey = p.y - a.y;
    return math.sqrt(ex * ex + ey * ey);
  }
  return ((p.x - a.x) * dy - (p.y - a.y) * dx).abs() / len;
}

void _dp(List<Pt> p, int a, int b, double eps, List<bool> keep) {
  if (b <= a + 1) return;
  var maxD = -1.0, idx = -1;
  for (var i = a + 1; i < b; i++) {
    final d = _perp(p[i], p[a], p[b]);
    if (d > maxD) {
      maxD = d;
      idx = i;
    }
  }
  if (maxD > eps && idx > 0) {
    keep[idx] = true;
    _dp(p, a, idx, eps, keep);
    _dp(p, idx, b, eps, keep);
  }
}

List<Pt> _dpClosed(List<Pt> pts, double eps) {
  if (pts.length < 4) return pts;
  final open = [...pts, pts.first];
  final keep = List<bool>.filled(open.length, false);
  keep[0] = true;
  keep[open.length - 1] = true;
  _dp(open, 0, open.length - 1, eps, keep);
  final out = <Pt>[];
  for (var i = 0; i < pts.length; i++) {
    if (keep[i]) out.add(pts[i]);
  }
  return out.length >= 3 ? out : pts;
}

List<VectorRegion> simplifyRegions(List<VectorRegion> regions, double epsilon) {
  if (epsilon <= 0) return regions;
  return regions
      .map((r) => VectorRegion(
          r.colorArgb, r.area, r.loops.map((l) => _dpClosed(l, epsilon)).toList()))
      .toList();
}
