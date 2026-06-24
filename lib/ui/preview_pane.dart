// lib/ui/preview_pane.dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as img;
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
