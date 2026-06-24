import 'models.dart';

String _hex(int argb) {
  final r = ((argb >> 16) & 0xFF).toRadixString(16).padLeft(2, '0');
  final g = ((argb >> 8) & 0xFF).toRadixString(16).padLeft(2, '0');
  final b = (argb & 0xFF).toRadixString(16).padLeft(2, '0');
  return '#$r$g$b';
}

String _n(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  return v.toStringAsFixed(2);
}

String buildSvg({
  required int width,
  required int height,
  required List<VectorRegion> regions,
  int? skipColorArgb,
  int? backgroundArgb,
}) {
  final sorted = [...regions]..sort((a, b) => b.area - a.area);
  final sb = StringBuffer();
  sb.write('<svg xmlns="http://www.w3.org/2000/svg" '
      'width="$width" height="$height" viewBox="0 0 $width $height">');
  if (backgroundArgb != null) {
    sb.write(
        '<rect x="0" y="0" width="$width" height="$height" fill="${_hex(backgroundArgb)}"/>');
  }
  for (final r in sorted) {
    if (skipColorArgb != null && r.colorArgb == skipColorArgb) continue;
    final d = StringBuffer();
    for (final loop in r.loops) {
      if (loop.length < 3) continue;
      d.write('M${_n(loop[0].x)} ${_n(loop[0].y)}');
      for (var i = 1; i < loop.length; i++) {
        d.write('L${_n(loop[i].x)} ${_n(loop[i].y)}');
      }
      d.write('Z');
    }
    if (d.isEmpty) continue;
    sb.write('<path d="$d" fill="${_hex(r.colorArgb)}"/>');
  }
  sb.write('</svg>');
  return sb.toString();
}
