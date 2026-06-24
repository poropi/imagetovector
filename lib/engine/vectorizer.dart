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
  final svg = buildSvg(
    width: img.width,
    height: img.height,
    regions: regions,
    skipColorArgb: skip,
  );

  final pathCount =
      regions.where((r) => skip == null || r.colorArgb != skip).length;
  return VectorizeResult(svg, pathCount);
}
