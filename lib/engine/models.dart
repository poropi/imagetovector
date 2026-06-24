import 'dart:typed_data';

class Pt {
  final double x, y;
  const Pt(this.x, this.y);
}

class RasterImage {
  final int width, height;
  final Uint32List pixels; // 0xAARRGGBB, length width*height
  RasterImage(this.width, this.height, this.pixels);
  int colorAt(int x, int y) => pixels[y * width + x];
}

class IndexedImage {
  final int width, height;
  final Uint8List indices; // palette index per pixel
  final List<int> palette; // ARGB colors
  IndexedImage(this.width, this.height, this.indices, this.palette);
  int indexAt(int x, int y) => indices[y * width + x];
}

class LabelMap {
  final int width, height;
  final Int32List labels; // label per pixel, 0..labelCount-1
  final int labelCount;
  final List<int> labelColor; // ARGB per label
  final List<int> labelArea; // pixel count per label
  LabelMap(this.width, this.height, this.labels, this.labelCount,
      this.labelColor, this.labelArea);
}

class VectorRegion {
  final int colorArgb;
  final int area;
  final List<List<Pt>> loops;
  VectorRegion(this.colorArgb, this.area, this.loops);
}

enum VectorMode { line, color }

class VectorizeParams {
  final VectorMode mode;
  final int colorCount; // 2..32 (color mode)
  final int threshold; // 0..255 (line mode)
  final double smoothness; // Douglas-Peucker epsilon (pixels)
  final int minRegionSize; // ignore regions smaller than this (pixels)

  const VectorizeParams({
    this.mode = VectorMode.line,
    this.colorCount = 8,
    this.threshold = 128,
    this.smoothness = 1.0,
    this.minRegionSize = 4,
  });

  VectorizeParams copyWith({
    VectorMode? mode,
    int? colorCount,
    int? threshold,
    double? smoothness,
    int? minRegionSize,
  }) {
    return VectorizeParams(
      mode: mode ?? this.mode,
      colorCount: colorCount ?? this.colorCount,
      threshold: threshold ?? this.threshold,
      smoothness: smoothness ?? this.smoothness,
      minRegionSize: minRegionSize ?? this.minRegionSize,
    );
  }
}

class VectorizeResult {
  final String svg;
  final int pathCount;
  const VectorizeResult(this.svg, this.pathCount);
}
