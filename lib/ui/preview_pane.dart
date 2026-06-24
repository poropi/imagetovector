// lib/ui/preview_pane.dart
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../state/app_state.dart';

class PreviewPane extends StatelessWidget {
  final AppState state;
  const PreviewPane({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final png = state.originalPng;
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
