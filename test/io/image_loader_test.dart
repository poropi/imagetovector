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
    expect(raster.colorAt(0, 0) >> 24, 0xFF);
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
