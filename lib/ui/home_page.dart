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
    try {
      final svg = state.exportSvg();
      if (svg == null) return;
      final ok = await saveSvg(svg);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ok ? 'SVGを保存しました' : '保存をキャンセルしました')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('保存に失敗しました: $e')));
      }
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
