import 'models.dart';
import 'quantize.dart';
import 'regions.dart';
import 'contour.dart';
import 'simplify.dart';
import 'svg_builder.dart';

const int _whiteArgb = 0xFFFFFFFF;

VectorizeResult vectorize(RasterImage img, VectorizeParams params) {
  final indexed = params.mode == VectorMode.line
      ? thresholdMono(img, params.threshold)
      : quantizeColors(img, params.colorCount.clamp(2, 32));

  final labels = labelRegions(indexed);
  var regions = traceContours(labels);

  // Filter tiny/noise regions.
  regions = regions.where((r) => r.area >= params.minRegionSize).toList();

  regions = simplifyRegions(regions, params.smoothness);

  final skip = params.mode == VectorMode.line ? _whiteArgb : null;

  // In color mode, add an opaque background rect using the largest-area
  // region's color so that small regions filtered by minRegionSize do not
  // leave transparent holes.
  int? backgroundArgb;
  if (params.mode == VectorMode.color && regions.isNotEmpty) {
    backgroundArgb = regions.reduce((a, b) => a.area >= b.area ? a : b).colorArgb;
  }

  final svg = buildSvg(
    width: img.width,
    height: img.height,
    regions: regions,
    skipColorArgb: skip,
    backgroundArgb: backgroundArgb,
  );

  final pathCount =
      regions.where((r) => skip == null || r.colorArgb != skip).length;
  return VectorizeResult(svg, pathCount);
}
