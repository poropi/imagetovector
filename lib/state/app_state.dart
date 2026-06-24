// lib/state/app_state.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../engine/models.dart';
import '../engine/runner.dart';
import '../engine/vectorizer.dart';
import '../io/image_loader.dart';

class AppState extends ChangeNotifier {
  static const int previewMaxDim = 1024;

  RasterImage? _original;
  Uint8List? _originalPng;
  VectorizeParams _params = const VectorizeParams();
  String? _svg;
  int _pathCount = 0;
  bool _isProcessing = false;
  String? _error;
  int _genId = 0;
  Timer? _debounce;

  RasterImage? get original => _original;

  /// PNG-encoded bytes of the original image, computed once on load.
  /// Null when no image is loaded or loading failed.
  Uint8List? get originalPng => _originalPng;

  VectorizeParams get params => _params;
  String? get svg => _svg;
  int get pathCount => _pathCount;
  bool get isProcessing => _isProcessing;
  String? get error => _error;

  Future<void> loadBytes(Uint8List bytes) async {
    try {
      _original = loadRasterImage(bytes);
      _originalPng = encodePng(_original!);
      _error = null;
      notifyListeners();
      await regenerate();
    } on FormatException catch (e) {
      _original = null;
      _originalPng = null;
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
