import 'dart:isolate';
import 'models.dart';
import 'vectorizer.dart';

Future<VectorizeResult> vectorizeAsync(
    RasterImage img, VectorizeParams params) {
  return Isolate.run(() => vectorize(img, params));
}
