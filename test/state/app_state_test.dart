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

  test('originalPng is non-null after successful loadBytes', () async {
    final state = AppState();
    await state.loadBytes(_redBluePng());
    expect(state.originalPng, isNotNull);
    expect(state.originalPng!.isNotEmpty, isTrue);
  });

  test('originalPng is null after failed loadBytes', () async {
    final state = AppState();
    await state.loadBytes(Uint8List.fromList([9, 9, 9]));
    expect(state.originalPng, isNull);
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
