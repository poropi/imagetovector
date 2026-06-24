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
