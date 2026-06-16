import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/features/editor/presentation/tools/compress_panel.dart';
import 'package:shrinky/features/editor/presentation/tools/resize_panel.dart';
import 'package:shrinky/features/editor/presentation/tools/edit_panel.dart';

class ToolsPanel extends ConsumerWidget {
  const ToolsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorProvider);
    final activeTool = state.activeTool;

    return Container(
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle indicator
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF374151),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Segmented Control
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child: Row(
              children: [
                _ToolTab(
                  icon: Icons.crop,
                  label: 'Edit',
                  isActive: activeTool == EditorTool.edit,
                  onTap: () => ref
                      .read(editorProvider.notifier)
                      .setTool(EditorTool.edit),
                ),
                const SizedBox(width: 8),
                _ToolTab(
                  icon: Icons.aspect_ratio,
                  label: 'Resize',
                  isActive: activeTool == EditorTool.resize,
                  onTap: () => ref
                      .read(editorProvider.notifier)
                      .setTool(EditorTool.resize),
                ),
                const SizedBox(width: 8),
                _ToolTab(
                  icon: Icons.compress,
                  label: 'Compress',
                  isActive: activeTool == EditorTool.compress,
                  onTap: () => ref
                      .read(editorProvider.notifier)
                      .setTool(EditorTool.compress),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),

          // Active Tool Content
          SizedBox(
            height: 250,
            child: Align(
              alignment: Alignment.topCenter,
              child: _buildToolContent(activeTool),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolContent(EditorTool tool) {
    switch (tool) {
      case EditorTool.edit:
        return const EditPanel();
      case EditorTool.resize:
        return const ResizePanel();
      case EditorTool.compress:
        return const CompressPanel();
    }
  }
}

class _ToolTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  const _ToolTab({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isActive ? theme.colorScheme.secondary : Colors.transparent,
            border: Border.all(
              color: isActive
                  ? theme.colorScheme.secondary
                  : theme.dividerColor,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isActive ? Colors.white : const Color(0xFFA3ADC2),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isActive ? Colors.white : const Color(0xFFA3ADC2),
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
