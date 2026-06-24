# Image to Vector Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a Flutter desktop app (macOS / Windows) that converts raster images (PNG等) into SVG vector images, supporting both line-art and full-color modes with live preview and adjustable parameters.

**Architecture:** Pure-Dart vectorization engine (no native deps), decoupled from Flutter, run inside an `Isolate`. UI layer (Flutter widgets + ChangeNotifier state) loads images, drives the engine, and renders the SVG preview. I/O layer handles decode (`image`), file dialogs (`file_selector`), and drag-and-drop (`desktop_drop`).

**Tech Stack:** Flutter 3.41.9 / Dart 3.11.5, packages: `image`, `flutter_svg`, `file_selector`, `desktop_drop`.

## Global Constraints

- Target platforms: macOS and Windows desktop only (no mobile/web).
- Output format: SVG only.
- Engine code under `lib/engine/` MUST NOT import `package:flutter/*` (keeps it unit-testable headless).
- Vectorization runs in an `Isolate` (via `Isolate.run`); the UI thread must never block on it.
- Two modes: `VectorMode.line` (mono threshold) and `VectorMode.color` (median-cut quantize).
- **v1 simplification:** paths are polygonal (`M`/`L`/`Z`). "Smoothness" maps to the Douglas-Peucker epsilon. Bezier curve fitting is deferred.

---

## File Structure

Engine (pure Dart, no Flutter):
- `lib/engine/models.dart` — `Pt`, `RasterImage`, `IndexedImage`, `LabelMap`, `VectorRegion`, `VectorMode`, `VectorizeParams`, `VectorizeResult`
- `lib/engine/quantize.dart` — `quantizeColors`, `thresholdMono`
- `lib/engine/regions.dart` — `labelRegions`
- `lib/engine/contour.dart` — `traceContours`
- `lib/engine/simplify.dart` — `simplifyRegions`
- `lib/engine/svg_builder.dart` — `buildSvg`
- `lib/engine/vectorizer.dart` — `vectorize` (orchestrator)
- `lib/engine/runner.dart` — `vectorizeAsync` (Isolate wrapper)

I/O:
- `lib/io/image_loader.dart` — `loadRasterImage`, `downscale`
- `lib/io/file_io.dart` — `pickImageBytes`, `saveSvg`

UI / state:
- `lib/state/app_state.dart` — `AppState extends ChangeNotifier`
- `lib/ui/home_page.dart` — main window scaffold + drag-and-drop
- `lib/ui/param_panel.dart` — mode switch + sliders
- `lib/ui/preview_pane.dart` — original image + SVG preview
- `lib/app.dart` — `MaterialApp`
- `lib/main.dart` — entry point

Tests: `test/engine/*_test.dart`, `test/state/app_state_test.dart`, `test/widget_smoke_test.dart`.

---

### Task 1: Project scaffold

**Files:**
- Create: project via `flutter create`
- Modify: `pubspec.yaml`

**Interfaces:**
- Consumes: nothing
- Produces: a runnable Flutter desktop project with dependencies installed

- [ ] **Step 1: Scaffold the Flutter project for desktop**

Run in the project root (`/Users/poropi/Documents/develop/imagetovector`):

```bash
flutter create . --project-name imagetovector --platforms=macos,windows --org com.imagetovector
```

- [ ] **Step 2: Add dependencies**

Run:

```bash
flutter pub add image flutter_svg file_selector desktop_drop
flutter pub add dev:flutter_lints
```

- [ ] **Step 3: Verify the project builds and tests run**

Run: `flutter analyze && flutter test`
Expected: analyze passes (0 errors), the default widget test passes.

- [ ] **Step 4: Remove the default counter test (it will be replaced)**

Delete `test/widget_test.dart` if present.

```bash
rm -f test/widget_test.dart
```

- [ ] **Step 5: Commit**

```bash
git init && git add -A && git commit -m "chore: scaffold Flutter desktop project with deps"
```

---

### Task 2: Core models

**Files:**
- Create: `lib/engine/models.dart`
- Test: `test/engine/models_test.dart`

**Interfaces:**
- Consumes: `dart:typed_data`
- Produces:
  - `class Pt { final double x, y; const Pt(this.x, this.y); }`
  - `class RasterImage { final int width, height; final Uint32List pixels; RasterImage(this.width, this.height, this.pixels); int colorAt(int x, int y); }` — pixels are `0xAARRGGBB`, length `width*height`
  - `class IndexedImage { final int width, height; final Uint8List indices; final List<int> palette; IndexedImage(this.width, this.height, this.indices, this.palette); int indexAt(int x, int y); }`
  - `class LabelMap { final int width, height; final Int32List labels; final int labelCount; final List<int> labelColor; final List<int> labelArea; LabelMap(...); }`
  - `class VectorRegion { final int colorArgb; final int area; final List<List<Pt>> loops; VectorRegion(this.colorArgb, this.area, this.loops); }`
  - `enum VectorMode { line, color }`
  - `class VectorizeParams { final VectorMode mode; final int colorCount; final int threshold; final double smoothness; final int minRegionSize; const VectorizeParams({...}); VectorizeParams copyWith({...}); }`
  - `class VectorizeResult { final String svg; final int pathCount; const VectorizeResult(this.svg, this.pathCount); }`

- [ ] **Step 1: Write the failing test**

```dart
// test/engine/models_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';

void main() {
  test('RasterImage.colorAt reads row-major pixels', () {
    final px = Uint32List.fromList([0xFF000000, 0xFFFFFFFF, 0xFFFF0000, 0xFF00FF00]);
    final img = RasterImage(2, 2, px);
    expect(img.colorAt(0, 0), 0xFF000000);
    expect(img.colorAt(1, 0), 0xFFFFFFFF);
    expect(img.colorAt(0, 1), 0xFFFF0000);
    expect(img.colorAt(1, 1), 0xFF00FF00);
  });

  test('VectorizeParams.copyWith overrides only given fields', () {
    const p = VectorizeParams(
      mode: VectorMode.color, colorCount: 8, threshold: 128,
      smoothness: 1.0, minRegionSize: 4,
    );
    final q = p.copyWith(colorCount: 16);
    expect(q.colorCount, 16);
    expect(q.mode, VectorMode.color);
    expect(q.threshold, 128);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/models_test.dart`
Expected: FAIL — `models.dart` not found / types undefined.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/engine/models.dart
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/models_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/models.dart test/engine/models_test.dart
git commit -m "feat: add core engine models"
```

---

### Task 3: Quantization (color median-cut + mono threshold)

**Files:**
- Create: `lib/engine/quantize.dart`
- Test: `test/engine/quantize_test.dart`

**Interfaces:**
- Consumes: `RasterImage`, `IndexedImage` from `models.dart`
- Produces:
  - `IndexedImage quantizeColors(RasterImage img, int colorCount)`
  - `IndexedImage thresholdMono(RasterImage img, int threshold)` — palette `[0xFFFFFFFF (white, idx 0), 0xFF000000 (black, idx 1)]`; luminance `< threshold` → index 1

- [ ] **Step 1: Write the failing test**

```dart
// test/engine/quantize_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/quantize.dart';

void main() {
  test('thresholdMono assigns dark pixels to index 1, light to 0', () {
    final px = Uint32List.fromList([0xFF000000, 0xFFFFFFFF]); // black, white
    final img = RasterImage(2, 1, px);
    final out = thresholdMono(img, 128);
    expect(out.indices[0], 1); // black -> idx 1
    expect(out.indices[1], 0); // white -> idx 0
    expect(out.palette, [0xFFFFFFFF, 0xFF000000]);
  });

  test('quantizeColors with 2 colors separates red and blue', () {
    final px = Uint32List.fromList([
      0xFFFF0000, 0xFFFF0000, 0xFF0000FF, 0xFF0000FF,
    ]);
    final img = RasterImage(2, 2, px);
    final out = quantizeColors(img, 2);
    expect(out.palette.length, 2);
    // The two reds share one index, the two blues another.
    expect(out.indices[0], out.indices[1]);
    expect(out.indices[2], out.indices[3]);
    expect(out.indices[0] == out.indices[2], isFalse);
  });

  test('quantizeColors tolerates fewer unique colors than requested', () {
    final px = Uint32List.fromList([0xFF101010, 0xFF101010]);
    final img = RasterImage(2, 1, px);
    final out = quantizeColors(img, 8);
    expect(out.palette.isNotEmpty, isTrue);
    expect(out.indices[0], out.indices[1]);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/quantize_test.dart`
Expected: FAIL — `quantize.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/engine/quantize.dart
import 'dart:typed_data';
import 'models.dart';

int _chan(int argb, int ch) {
  switch (ch) {
    case 0:
      return (argb >> 16) & 0xFF; // R
    case 1:
      return (argb >> 8) & 0xFF; // G
    default:
      return argb & 0xFF; // B
  }
}

int _luminance(int argb) {
  final r = (argb >> 16) & 0xFF;
  final g = (argb >> 8) & 0xFF;
  final b = argb & 0xFF;
  return (0.299 * r + 0.587 * g + 0.114 * b).round();
}

int _avg(List<int> box) {
  var r = 0, g = 0, b = 0;
  for (final c in box) {
    r += (c >> 16) & 0xFF;
    g += (c >> 8) & 0xFF;
    b += c & 0xFF;
  }
  final n = box.length;
  return 0xFF000000 | ((r ~/ n) << 16) | ((g ~/ n) << 8) | (b ~/ n);
}

int _nearest(List<int> palette, int argb) {
  final r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
  var best = 0, bestD = 1 << 30;
  for (var i = 0; i < palette.length; i++) {
    final p = palette[i];
    final dr = r - ((p >> 16) & 0xFF);
    final dg = g - ((p >> 8) & 0xFF);
    final db = b - (p & 0xFF);
    final d = dr * dr + dg * dg + db * db;
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

IndexedImage thresholdMono(RasterImage img, int threshold) {
  final n = img.width * img.height;
  final indices = Uint8List(n);
  for (var i = 0; i < n; i++) {
    indices[i] = _luminance(img.pixels[i]) < threshold ? 1 : 0;
  }
  return IndexedImage(img.width, img.height, indices, [0xFFFFFFFF, 0xFF000000]);
}

IndexedImage quantizeColors(RasterImage img, int colorCount) {
  final n = img.width * img.height;
  final colors = List<int>.generate(n, (i) => img.pixels[i] | 0xFF000000);
  var boxes = <List<int>>[colors];

  while (boxes.length < colorCount) {
    var bi = -1, bestRange = -1, bestCh = 0;
    for (var i = 0; i < boxes.length; i++) {
      final box = boxes[i];
      if (box.length < 2) continue;
      for (var ch = 0; ch < 3; ch++) {
        var mn = 255, mx = 0;
        for (final c in box) {
          final v = _chan(c, ch);
          if (v < mn) mn = v;
          if (v > mx) mx = v;
        }
        final range = mx - mn;
        if (range > bestRange) {
          bestRange = range;
          bi = i;
          bestCh = ch;
        }
      }
    }
    if (bi < 0 || bestRange <= 0) break; // cannot split further
    final box = boxes[bi];
    box.sort((a, c) => _chan(a, bestCh) - _chan(c, bestCh));
    final mid = box.length ~/ 2;
    boxes[bi] = box.sublist(0, mid);
    boxes.add(box.sublist(mid));
  }

  final palette = boxes.map(_avg).toList();
  final indices = Uint8List(n);
  for (var i = 0; i < n; i++) {
    indices[i] = _nearest(palette, img.pixels[i] | 0xFF000000);
  }
  return IndexedImage(img.width, img.height, indices, palette);
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/quantize_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/quantize.dart test/engine/quantize_test.dart
git commit -m "feat: add color quantization and mono threshold"
```

---

### Task 4: Connected-component labeling

**Files:**
- Create: `lib/engine/regions.dart`
- Test: `test/engine/regions_test.dart`

**Interfaces:**
- Consumes: `IndexedImage`, `LabelMap` from `models.dart`
- Produces: `LabelMap labelRegions(IndexedImage img)` — 4-connectivity, each region one label; `labelColor[label]` is the palette ARGB; `labelArea[label]` is pixel count

- [ ] **Step 1: Write the failing test**

```dart
// test/engine/regions_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/regions.dart';

IndexedImage _img(int w, int h, List<int> idx, List<int> palette) =>
    IndexedImage(w, h, Uint8List.fromList(idx), palette);

void main() {
  test('uniform image yields one label', () {
    final img = _img(2, 2, [0, 0, 0, 0], [0xFFFFFFFF]);
    final m = labelRegions(img);
    expect(m.labelCount, 1);
    expect(m.labelArea[0], 4);
    expect(m.labelColor[0], 0xFFFFFFFF);
  });

  test('two diagonal-only touching same-index pixels are separate (4-conn)', () {
    // index layout:
    // 1 0
    // 0 1   -> the two 1s touch only diagonally => 2 separate regions
    final img = _img(2, 2, [1, 0, 0, 1], [0xFFFFFFFF, 0xFF000000]);
    final m = labelRegions(img);
    expect(m.labelCount, 3); // two single "1" regions + one "0" region? -> see below
  });

  test('areas sum to pixel count', () {
    final img = _img(3, 1, [0, 1, 1], [0xFFFFFFFF, 0xFF000000]);
    final m = labelRegions(img);
    expect(m.labelArea.reduce((a, b) => a + b), 3);
  });
}
```

Note for the diagonal test: the `0` pixels at (1,0) and (0,1) are also diagonal-only to each other, so they are 2 separate regions too. Total = 4 single-pixel regions. Fix the expectation:

```dart
    expect(m.labelCount, 4);
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/regions_test.dart`
Expected: FAIL — `regions.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/engine/regions.dart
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/regions_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/regions.dart test/engine/regions_test.dart
git commit -m "feat: add connected-component labeling"
```

---

### Task 5: Contour tracing

**Files:**
- Create: `lib/engine/contour.dart`
- Test: `test/engine/contour_test.dart`

**Interfaces:**
- Consumes: `LabelMap`, `VectorRegion`, `Pt` from `models.dart`
- Produces: `List<VectorRegion> traceContours(LabelMap map)` — one `VectorRegion` per label. Each region's `loops` are closed polygons in pixel-corner coordinates (range `0..width`, `0..height`), built by emitting cell-border edges (clockwise per cell) and chaining them. A single isolated pixel at (x,y) produces the loop `[(x,y),(x+1,y),(x+1,y+1),(x,y+1)]`.

- [ ] **Step 1: Write the failing test**

```dart
// test/engine/contour_test.dart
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
    final corners = loop.map((p) => '${p.x},${p.y}').toSet();
    expect(corners, {'0.0,0.0', '2.0,0.0', '2.0,1.0', '0.0,1.0'});
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/contour_test.dart`
Expected: FAIL — `contour.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/engine/contour.dart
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
      if (loop.length >= 3) loops.add(loop);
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/contour_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/contour.dart test/engine/contour_test.dart
git commit -m "feat: add contour tracing via cell-edge chaining"
```

---

### Task 6: Path simplification (Douglas-Peucker)

**Files:**
- Create: `lib/engine/simplify.dart`
- Test: `test/engine/simplify_test.dart`

**Interfaces:**
- Consumes: `VectorRegion`, `Pt` from `models.dart`
- Produces: `List<VectorRegion> simplifyRegions(List<VectorRegion> regions, double epsilon)` — applies closed-loop Douglas-Peucker to each loop. `epsilon <= 0` returns input unchanged. Loops simplifying below 3 points keep their original points.

- [ ] **Step 1: Write the failing test**

```dart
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/simplify_test.dart`
Expected: FAIL — `simplify.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/simplify_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/simplify.dart test/engine/simplify_test.dart
git commit -m "feat: add Douglas-Peucker path simplification"
```

---

### Task 7: SVG builder

**Files:**
- Create: `lib/engine/svg_builder.dart`
- Test: `test/engine/svg_builder_test.dart`

**Interfaces:**
- Consumes: `VectorRegion` from `models.dart`
- Produces: `String buildSvg({required int width, required int height, required List<VectorRegion> regions, int? skipColorArgb})` — regions sorted by area descending (painter's algorithm: large/background first). Regions whose `colorArgb == skipColorArgb` are skipped (used to drop the white background in line mode). Each region becomes one `<path d="..." fill="#rrggbb"/>`; loops shorter than 3 points are skipped.

- [ ] **Step 1: Write the failing test**

```dart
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/svg_builder_test.dart`
Expected: FAIL — `svg_builder.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/engine/svg_builder.dart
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
}) {
  final sorted = [...regions]..sort((a, b) => b.area - a.area);
  final sb = StringBuffer();
  sb.write('<svg xmlns="http://www.w3.org/2000/svg" '
      'width="$width" height="$height" viewBox="0 0 $width $height">');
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/svg_builder_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/svg_builder.dart test/engine/svg_builder_test.dart
git commit -m "feat: add SVG builder"
```

---

### Task 8: Vectorizer orchestrator

**Files:**
- Create: `lib/engine/vectorizer.dart`
- Test: `test/engine/vectorizer_test.dart`

**Interfaces:**
- Consumes: `quantizeColors`, `thresholdMono`, `labelRegions`, `traceContours`, `simplifyRegions`, `buildSvg`, and all models
- Produces: `VectorizeResult vectorize(RasterImage img, VectorizeParams params)` — pipeline: quantize/threshold → label → trace → filter by `minRegionSize` (drop white background `0xFFFFFFFF` in line mode) → simplify(`smoothness`) → buildSvg. `pathCount` = number of emitted regions.

- [ ] **Step 1: Write the failing test**

```dart
// test/engine/vectorizer_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/vectorizer.dart';

void main() {
  test('line mode produces an svg containing a black path', () {
    // 2x2: top-left black, rest white
    final px = Uint32List.fromList([
      0xFF000000, 0xFFFFFFFF,
      0xFFFFFFFF, 0xFFFFFFFF,
    ]);
    final img = RasterImage(2, 2, px);
    const params = VectorizeParams(
      mode: VectorMode.line, threshold: 128, smoothness: 0, minRegionSize: 1,
    );
    final result = vectorize(img, params);
    expect(result.svg, contains('<svg'));
    expect(result.svg, contains('#000000'));
    expect(result.svg, isNot(contains('#ffffff'))); // white bg dropped
    expect(result.pathCount, 1);
  });

  test('color mode emits multiple colored paths', () {
    final px = Uint32List.fromList([
      0xFFFF0000, 0xFF0000FF,
      0xFFFF0000, 0xFF0000FF,
    ]);
    final img = RasterImage(2, 2, px);
    const params = VectorizeParams(
      mode: VectorMode.color, colorCount: 2, smoothness: 0, minRegionSize: 1,
    );
    final result = vectorize(img, params);
    expect(result.pathCount, greaterThanOrEqualTo(2));
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/vectorizer_test.dart`
Expected: FAIL — `vectorizer.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/engine/vectorizer.dart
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/vectorizer_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/vectorizer.dart test/engine/vectorizer_test.dart
git commit -m "feat: add vectorizer pipeline orchestrator"
```

---

### Task 9: Isolate runner

**Files:**
- Create: `lib/engine/runner.dart`
- Test: `test/engine/runner_test.dart`

**Interfaces:**
- Consumes: `vectorize`, `RasterImage`, `VectorizeParams`, `VectorizeResult`
- Produces: `Future<VectorizeResult> vectorizeAsync(RasterImage img, VectorizeParams params)` — runs `vectorize` on a background isolate via `Isolate.run`.

- [ ] **Step 1: Write the failing test**

```dart
// test/engine/runner_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/engine/runner.dart';

void main() {
  test('vectorizeAsync returns a result off the main isolate', () async {
    final px = Uint32List.fromList([0xFF000000, 0xFFFFFFFF]);
    final img = RasterImage(2, 1, px);
    const params = VectorizeParams(
        mode: VectorMode.line, threshold: 128, minRegionSize: 1);
    final result = await vectorizeAsync(img, params);
    expect(result.svg, contains('<svg'));
    expect(result.pathCount, 1);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/engine/runner_test.dart`
Expected: FAIL — `runner.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/engine/runner.dart
import 'dart:isolate';
import 'models.dart';
import 'vectorizer.dart';

Future<VectorizeResult> vectorizeAsync(
    RasterImage img, VectorizeParams params) {
  return Isolate.run(() => vectorize(img, params));
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/engine/runner_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/engine/runner.dart test/engine/runner_test.dart
git commit -m "feat: run vectorization on a background isolate"
```

---

### Task 10: Image loader

**Files:**
- Create: `lib/io/image_loader.dart`
- Test: `test/io/image_loader_test.dart`

**Interfaces:**
- Consumes: `RasterImage`, package `image` (imported as `img`)
- Produces:
  - `RasterImage loadRasterImage(Uint8List bytes)` — decodes via `img.decodeImage`; throws `FormatException` on unsupported/corrupt data
  - `RasterImage downscale(RasterImage src, int maxDim)` — nearest-neighbor downscale so neither dimension exceeds `maxDim`; returns `src` unchanged if already within bounds

- [ ] **Step 1: Write the failing test**

```dart
// test/io/image_loader_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/io/image_loader.dart';

void main() {
  test('loadRasterImage decodes a PNG into ARGB pixels', () {
    final im = img.Image(width: 2, height: 1);
    im.setPixelRgb(0, 0, 255, 0, 0); // red
    im.setPixelRgb(1, 0, 0, 0, 255); // blue
    final png = Uint8List.fromList(img.encodePng(im));

    final raster = loadRasterImage(png);
    expect(raster.width, 2);
    expect(raster.colorAt(0, 0) & 0xFFFFFF, 0xFF0000);
    expect(raster.colorAt(1, 0) & 0xFFFFFF, 0x0000FF);
  });

  test('loadRasterImage throws on garbage bytes', () {
    expect(() => loadRasterImage(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<FormatException>()));
  });

  test('downscale caps the largest dimension', () {
    final big = RasterImage(4, 2, Uint32List(8)..fillRange(0, 8, 0xFF010203));
    final small = downscale(big, 2);
    expect(small.width, 2);
    expect(small.height, 1);
  });

  test('downscale returns the same image when within bounds', () {
    final r = RasterImage(2, 2, Uint32List(4));
    expect(identical(downscale(r, 10), r), isTrue);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/io/image_loader_test.dart`
Expected: FAIL — `image_loader.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/io/image_loader.dart
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import '../engine/models.dart';

RasterImage _fromImage(img.Image im) {
  final w = im.width, h = im.height;
  final px = Uint32List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = im.getPixel(x, y);
      px[y * w + x] = (0xFF << 24) |
          (p.r.toInt() << 16) |
          (p.g.toInt() << 8) |
          p.b.toInt();
    }
  }
  return RasterImage(w, h, px);
}

RasterImage loadRasterImage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Unsupported or corrupt image');
  }
  return _fromImage(decoded);
}

RasterImage downscale(RasterImage src, int maxDim) {
  if (src.width <= maxDim && src.height <= maxDim) return src;
  final scale = maxDim / (src.width > src.height ? src.width : src.height);
  final nw = (src.width * scale).floor().clamp(1, src.width);
  final nh = (src.height * scale).floor().clamp(1, src.height);
  final out = Uint32List(nw * nh);
  for (var y = 0; y < nh; y++) {
    final sy = (y / scale).floor().clamp(0, src.height - 1);
    for (var x = 0; x < nw; x++) {
      final sx = (x / scale).floor().clamp(0, src.width - 1);
      out[y * nw + x] = src.pixels[sy * src.width + sx];
    }
  }
  return RasterImage(nw, nh, out);
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/io/image_loader_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/io/image_loader.dart test/io/image_loader_test.dart
git commit -m "feat: add image loader and downscale"
```

---

### Task 11: File I/O (open / save dialogs)

**Files:**
- Create: `lib/io/file_io.dart`

**Interfaces:**
- Consumes: package `file_selector`
- Produces:
  - `Future<Uint8List?> pickImageBytes()` — opens a file picker filtered to PNG/JPG/BMP/GIF/WebP; returns bytes or `null` if cancelled
  - `Future<bool> saveSvg(String svg, {String suggestedName = 'output.svg'})` — opens a save dialog; writes UTF-8 SVG; returns `false` if cancelled

This task has no unit test (it drives OS file dialogs, which can't run headless). Verification is manual in Task 13. Keep it minimal and isolated.

- [ ] **Step 1: Write the implementation**

```dart
// lib/io/file_io.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';

Future<Uint8List?> pickImageBytes() async {
  const typeGroup = XTypeGroup(
    label: 'images',
    extensions: ['png', 'jpg', 'jpeg', 'bmp', 'gif', 'webp'],
  );
  final file = await openFile(acceptedTypeGroups: [typeGroup]);
  if (file == null) return null;
  return file.readAsBytes();
}

Future<bool> saveSvg(String svg, {String suggestedName = 'output.svg'}) async {
  final location = await getSaveLocation(
    suggestedName: suggestedName,
    acceptedTypeGroups: const [
      XTypeGroup(label: 'SVG', extensions: ['svg']),
    ],
  );
  if (location == null) return false;
  await File(location.path).writeAsString(svg, encoding: utf8);
  return true;
}
```

- [ ] **Step 2: Verify it compiles**

Run: `flutter analyze lib/io/file_io.dart`
Expected: no errors.

- [ ] **Step 3: Commit**

```bash
git add lib/io/file_io.dart
git commit -m "feat: add file open/save I/O"
```

---

### Task 12: App state

**Files:**
- Create: `lib/state/app_state.dart`
- Test: `test/state/app_state_test.dart`

**Interfaces:**
- Consumes: `RasterImage`, `VectorizeParams`, `VectorMode`, `vectorizeAsync`, `loadRasterImage`, `downscale`
- Produces: `class AppState extends ChangeNotifier` with:
  - getters: `RasterImage? original`, `VectorizeParams params`, `String? svg`, `bool isProcessing`, `String? error`, `int pathCount`
  - `Future<void> loadBytes(Uint8List bytes)` — decode, store original, regenerate
  - `void updateParams(VectorizeParams p)` — store params, regenerate (debounced 250ms)
  - `Future<void> regenerate()` — downscale original to `previewMaxDim` (default 1024), call `vectorizeAsync`, set `svg`/`pathCount`, manage `isProcessing`/`error`, drop stale results
  - `String? exportSvg()` — synchronously return the current full-resolution SVG via `vectorize` on the original (no downscale); returns `null` if no image
  - static `const int previewMaxDim = 1024;`

Concurrency note: tag each regenerate with an incrementing `_genId`; ignore results whose id is stale so rapid slider changes don't show an out-of-date preview.

- [ ] **Step 1: Write the failing test**

```dart
// test/state/app_state_test.dart
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:imagetovector/engine/models.dart';
import 'package:imagetovector/state/app_state.dart';

Uint8List _redBluePng() {
  final im = img.Image(width: 2, height: 1);
  im.setPixelRgb(0, 0, 0, 0, 0); // black
  im.setPixelRgb(1, 0, 255, 255, 255); // white
  return Uint8List.fromList(img.encodePng(im));
}

void main() {
  test('loadBytes populates original and produces svg', () async {
    final state = AppState();
    await state.loadBytes(_redBluePng());
    expect(state.original, isNotNull);
    expect(state.isProcessing, isFalse);
    expect(state.svg, contains('<svg'));
    expect(state.error, isNull);
  });

  test('loadBytes sets error on garbage and keeps app alive', () async {
    final state = AppState();
    await state.loadBytes(Uint8List.fromList([9, 9, 9]));
    expect(state.error, isNotNull);
    expect(state.original, isNull);
  });

  test('updateParams stores new params', () async {
    final state = AppState();
    await state.loadBytes(_redBluePng());
    state.updateParams(state.params.copyWith(mode: VectorMode.color, colorCount: 4));
    expect(state.params.mode, VectorMode.color);
    expect(state.params.colorCount, 4);
  });
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/state/app_state_test.dart`
Expected: FAIL — `app_state.dart` not found.

- [ ] **Step 3: Write minimal implementation**

```dart
// lib/state/app_state.dart
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import '../engine/models.dart';
import '../engine/runner.dart';
import '../engine/vectorizer.dart';
import '../io/image_loader.dart';

class AppState extends ChangeNotifier {
  static const int previewMaxDim = 1024;

  RasterImage? _original;
  VectorizeParams _params = const VectorizeParams();
  String? _svg;
  int _pathCount = 0;
  bool _isProcessing = false;
  String? _error;
  int _genId = 0;
  Timer? _debounce;

  RasterImage? get original => _original;
  VectorizeParams get params => _params;
  String? get svg => _svg;
  int get pathCount => _pathCount;
  bool get isProcessing => _isProcessing;
  String? get error => _error;

  Future<void> loadBytes(Uint8List bytes) async {
    try {
      _original = loadRasterImage(bytes);
      _error = null;
      notifyListeners();
      await regenerate();
    } on FormatException catch (e) {
      _original = null;
      _svg = null;
      _error = e.message;
      notifyListeners();
    }
  }

  void updateParams(VectorizeParams p) {
    _params = p;
    notifyListeners();
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), regenerate);
  }

  Future<void> regenerate() async {
    final src = _original;
    if (src == null) return;
    final id = ++_genId;
    _isProcessing = true;
    _error = null;
    notifyListeners();
    try {
      final preview = downscale(src, previewMaxDim);
      final result = await vectorizeAsync(preview, _params);
      if (id != _genId) return; // stale
      _svg = result.svg;
      _pathCount = result.pathCount;
    } catch (e) {
      if (id != _genId) return;
      _error = '$e';
    } finally {
      if (id == _genId) {
        _isProcessing = false;
        notifyListeners();
      }
    }
  }

  String? exportSvg() {
    final src = _original;
    if (src == null) return null;
    return vectorize(src, _params).svg; // full resolution
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/state/app_state_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/state/app_state.dart test/state/app_state_test.dart
git commit -m "feat: add AppState with debounced regeneration"
```

---

### Task 13: UI assembly (window, panel, preview, drag-and-drop)

**Files:**
- Create: `lib/ui/param_panel.dart`, `lib/ui/preview_pane.dart`, `lib/ui/home_page.dart`, `lib/app.dart`
- Modify: `lib/main.dart`
- Test: `test/widget_smoke_test.dart`

**Interfaces:**
- Consumes: `AppState`, `VectorizeParams`, `VectorMode`, `pickImageBytes`, `saveSvg`, `flutter_svg`, `desktop_drop`
- Produces: a single-window UI wiring `AppState` to the engine. `MyApp` is the root widget exported from `lib/app.dart`.

State is shared by constructing one `AppState` in `MyApp` and passing it down via constructor (no extra state-management package needed). Widgets listen with `AnimatedBuilder(animation: state, ...)`.

- [ ] **Step 1: Write the param panel**

```dart
// lib/ui/param_panel.dart
import 'package:flutter/material.dart';
import '../engine/models.dart';
import '../state/app_state.dart';

class ParamPanel extends StatelessWidget {
  final AppState state;
  const ParamPanel({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final p = state.params;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('モード', style: TextStyle(fontWeight: FontWeight.bold)),
          SegmentedButton<VectorMode>(
            segments: const [
              ButtonSegment(value: VectorMode.line, label: Text('線画')),
              ButtonSegment(value: VectorMode.color, label: Text('カラー')),
            ],
            selected: {p.mode},
            onSelectionChanged: (s) =>
                state.updateParams(p.copyWith(mode: s.first)),
          ),
          const SizedBox(height: 16),
          if (p.mode == VectorMode.color) ...[
            Text('色数: ${p.colorCount}'),
            Slider(
              min: 2, max: 32, divisions: 30, value: p.colorCount.toDouble(),
              onChanged: (v) =>
                  state.updateParams(p.copyWith(colorCount: v.round())),
            ),
          ] else ...[
            Text('しきい値: ${p.threshold}'),
            Slider(
              min: 0, max: 255, divisions: 255, value: p.threshold.toDouble(),
              onChanged: (v) =>
                  state.updateParams(p.copyWith(threshold: v.round())),
            ),
          ],
          Text('なめらかさ: ${p.smoothness.toStringAsFixed(1)}'),
          Slider(
            min: 0, max: 5, divisions: 50, value: p.smoothness,
            onChanged: (v) => state.updateParams(p.copyWith(smoothness: v)),
          ),
          Text('最小領域サイズ: ${p.minRegionSize}'),
          Slider(
            min: 1, max: 200, divisions: 199, value: p.minRegionSize.toDouble(),
            onChanged: (v) =>
                state.updateParams(p.copyWith(minRegionSize: v.round())),
          ),
          const SizedBox(height: 8),
          if (state.pathCount > 0) Text('パス数: ${state.pathCount}'),
        ],
      ),
    );
  }
}
```

- [ ] **Step 2: Write the preview pane**

```dart
// lib/ui/preview_pane.dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as img;
import '../engine/models.dart';
import '../state/app_state.dart';

class PreviewPane extends StatelessWidget {
  final AppState state;
  const PreviewPane({super.key, required this.state});

  Uint8List? _originalPng() {
    final r = state.original;
    if (r == null) return null;
    final im = img.Image(width: r.width, height: r.height);
    for (var y = 0; y < r.height; y++) {
      for (var x = 0; x < r.width; x++) {
        final c = r.colorAt(x, y);
        im.setPixelRgb(x, y, (c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF);
      }
    }
    return Uint8List.fromList(img.encodePng(im));
  }

  @override
  Widget build(BuildContext context) {
    final png = _originalPng();
    return Row(
      children: [
        Expanded(
          child: _panel(
            '元画像',
            png == null
                ? const Center(child: Text('画像をドロップ / 開く'))
                : Image.memory(png, fit: BoxFit.contain),
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: _panel(
            'ベクター結果',
            state.svg == null
                ? const Center(child: Text('—'))
                : SvgPicture.string(state.svg!, fit: BoxFit.contain),
          ),
        ),
      ],
    );
  }

  Widget _panel(String title, Widget child) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          color: Colors.black12,
          child: Text(title, textAlign: TextAlign.center),
        ),
        Expanded(child: Padding(padding: const EdgeInsets.all(8), child: child)),
      ],
    );
  }
}
```

- [ ] **Step 3: Write the home page (toolbar + drag-and-drop + layout)**

```dart
// lib/ui/home_page.dart
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import '../io/file_io.dart';
import '../state/app_state.dart';
import 'param_panel.dart';
import 'preview_pane.dart';

class HomePage extends StatelessWidget {
  final AppState state;
  const HomePage({super.key, required this.state});

  Future<void> _open() async {
    final bytes = await pickImageBytes();
    if (bytes != null) await state.loadBytes(bytes);
  }

  Future<void> _save(BuildContext context) async {
    final svg = state.exportSvg();
    if (svg == null) return;
    final ok = await saveSvg(svg);
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('SVGを保存しました')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Image to Vector'),
            actions: [
              TextButton.icon(
                onPressed: _open,
                icon: const Icon(Icons.folder_open),
                label: const Text('開く'),
              ),
              TextButton.icon(
                onPressed: state.original == null ? null : () => _save(context),
                icon: const Icon(Icons.save),
                label: const Text('SVG保存'),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: DropTarget(
            onDragDone: (detail) async {
              if (detail.files.isEmpty) return;
              final bytes = await detail.files.first.readAsBytes();
              await state.loadBytes(bytes);
            },
            child: Stack(
              children: [
                Row(
                  children: [
                    Expanded(child: PreviewPane(state: state)),
                    const VerticalDivider(width: 1),
                    SizedBox(width: 300, child: ParamPanel(state: state)),
                  ],
                ),
                if (state.isProcessing)
                  const Positioned(
                    top: 8, right: 8,
                    child: SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (state.error != null)
                  Positioned(
                    bottom: 8, left: 8,
                    child: Material(
                      color: Colors.red.shade100,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text('エラー: ${state.error}'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
```

- [ ] **Step 4: Write the app root and main entry**

```dart
// lib/app.dart
import 'package:flutter/material.dart';
import 'state/app_state.dart';
import 'ui/home_page.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AppState _state = AppState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Image to Vector',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: HomePage(state: _state),
    );
  }
}
```

```dart
// lib/main.dart
import 'package:flutter/material.dart';
import 'app.dart';

void main() {
  runApp(const MyApp());
}
```

- [ ] **Step 5: Write the widget smoke test**

```dart
// test/widget_smoke_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/app.dart';

void main() {
  testWidgets('app boots with title and open/save actions', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Image to Vector'), findsOneWidget);
    expect(find.text('開く'), findsOneWidget);
    expect(find.text('SVG保存'), findsOneWidget);
    expect(find.text('画像をドロップ / 開く'), findsOneWidget);
  });
}
```

- [ ] **Step 6: Run analyze and the full test suite**

Run: `flutter analyze && flutter test`
Expected: analyze passes; all tests (engine, io, state, widget smoke) PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/ui lib/app.dart lib/main.dart test/widget_smoke_test.dart
git commit -m "feat: assemble desktop UI with preview, params, drag-and-drop"
```

---

### Task 14: Desktop run verification

**Files:** none (manual verification)

**Interfaces:**
- Consumes: the assembled app
- Produces: confirmation the app runs on the host desktop platform

- [ ] **Step 1: Run on the host platform (macOS)**

Run: `flutter run -d macos`
Expected: window opens titled "Image to Vector".

- [ ] **Step 2: Manual smoke checks**

- Click 開く → select a PNG → original shows on the left, vector preview on the right.
- Drag-and-drop a PNG onto the window → loads.
- Toggle 線画 / カラー and move sliders → preview updates (with a brief spinner).
- Click SVG保存 → choose a path → file is written; open it in a browser to confirm it renders.

- [ ] **Step 3: Commit any fixes found during verification**

```bash
git add -A
git commit -m "fix: address issues found during desktop verification"
```

(Windows build uses `flutter build windows` / `flutter run -d windows` on a Windows host; the codebase is platform-neutral so no code changes are expected.)

---

## Self-Review

**Spec coverage:**
- Both modes (line + color) → Tasks 3, 8 (`thresholdMono` / `quantizeColors`, `vectorize` mode branch). ✓
- SVG output only → Task 7 `buildSvg`. ✓
- Preview → Task 13 `PreviewPane` + `SvgPicture.string`. ✓
- Parameter adjustment, realtime → Task 12 debounced `updateParams` + Task 13 sliders. ✓
- Drag-and-drop → Task 13 `DropTarget`. ✓
- Pure-Dart engine, no Flutter import → Tasks 2-9 (engine files import only `dart:*` + sibling models). ✓
- Isolate execution → Task 9 `vectorizeAsync`. ✓
- Error handling (corrupt image, continue) → Task 12 `loadBytes` catch + Task 13 error banner. ✓
- Huge-image auto-downscale → Task 10 `downscale` + Task 12 `previewMaxDim`. ✓
- Min-region noise filter → Task 8 area filter. ✓
- Unit tests on engine → Tasks 2-10. ✓
- Widget smoke test → Task 13. ✓
- Dependencies (`image`, `flutter_svg`, `file_selector`, `desktop_drop`) → Task 1. ✓
- macOS/Windows → Task 1 scaffold platforms + Task 14 run. ✓
- Bezier deferral noted → Global Constraints. ✓ (documented divergence from spec wording)

**Placeholder scan:** No TBD/TODO; every code step has complete code. ✓

**Type consistency:** `RasterImage(width,height,Uint32List)`, `IndexedImage(w,h,Uint8List,List<int>)`, `LabelMap(w,h,Int32List,int,List<int>,List<int>)`, `VectorRegion(int,int,List<List<Pt>>)`, `VectorizeParams`/`copyWith`, `VectorizeResult(svg,pathCount)`, `vectorize`/`vectorizeAsync`, `buildSvg({width,height,regions,skipColorArgb})`, `loadRasterImage`/`downscale`, `AppState` getters/methods — all consistent across consuming tasks. ✓
