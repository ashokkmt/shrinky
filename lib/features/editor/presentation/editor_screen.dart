import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'package:shrinky/core/telemetry/telemetry_config.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/performance_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_telemetry.dart';
import 'package:shrinky/features/editor/presentation/tools_panel.dart';
import 'package:shrinky/features/editor/presentation/footer_panel.dart';
import 'package:shrinky/features/editor/presentation/interactive_edit_view.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  bool _showOriginal = false;

  Future<bool> _showDiscardDialog(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('All unsaved edits will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider);
    final isLoaded = state.engine != null;

    final String filename = state.originalFilePath != null 
        ? p.basename(state.originalFilePath!) 
        : 'No Image';
        
    final String dimensions = state.originalWidth != null && state.originalHeight != null
        ? '${state.originalWidth} × ${state.originalHeight}'
        : '';

    return PopScope(
      canPop: !isLoaded,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final shouldPop = await _showDiscardDialog(context);
        if (shouldPop) {
          ref.read(editorProvider.notifier).reset();
          if (context.mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Theme.of(context).colorScheme.surface,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: isLoaded ? BackButton(
            onPressed: () async {
              final shouldPop = await _showDiscardDialog(context);
              if (shouldPop) {
                ref.read(editorProvider.notifier).reset();
                if (context.mounted) Navigator.of(context).pop();
              }
            },
          ) : null,
          title: isLoaded ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(filename, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              if (dimensions.isNotEmpty)
                Text(dimensions, style: const TextStyle(fontSize: 11, color: Colors.white70)),
            ],
          ) : const Text('Image Optimizer', style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          actions: isLoaded ? [
            IconButton(
              icon: const Icon(Icons.undo),
              onPressed: state.canUndo ? () => ref.read(editorProvider.notifier).undo() : null,
            ),
            IconButton(
              icon: const Icon(Icons.redo),
              onPressed: state.canRedo ? () => ref.read(editorProvider.notifier).redo() : null,
            ),
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () {
                // Overflow menu placeholder
              },
            ),
          ] : null,
        ),
        body: Column(
          children: [
            // IMAGE PREVIEW PANEL
            Expanded(
              child: _buildPreviewArea(context, state),
            ),
            
            // TOOLS PANEL
            if (isLoaded)
              const ToolsPanel(), // The ToolsPanel handles Crop vs Resize vs Compress now internally
              
              if (isLoaded)
                const FooterPanel(),
              
              if (isLoaded && TelemetryConfig.showOverlay)
                const PerformanceOverlay(),
            ],
          ),
        ),
    );
  }

  Widget _buildPreviewArea(BuildContext context, EditorState state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.originalFilePath == null || state.originalPreviewBytes == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_outlined, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text('No Image Selected', style: TextStyle(color: Colors.grey.shade600, fontSize: 16)),
          ],
        ),
      );
    }

    final isShowingOriginal = _showOriginal;

    return Stack(
      children: [
        // Main Interactive Image Viewer (Always the Edit View)
        Positioned.fill(
          child: InteractiveEditView(
            imageBytes: isShowingOriginal ? state.originalPreviewBytes! : (state.previewBytes ?? state.originalPreviewBytes!),
            isShowingOriginal: isShowingOriginal,
          ),
        ),
          
        // Overlay Top Label (shows Original when held)
        if (isShowingOriginal)
          Positioned(
            top: 16,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF21283B),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text('Original', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ),

        // Optimizing State Overlay
        if (state.isOptimizing)
          Positioned.fill(
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26)],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).primaryColor)),
                    const SizedBox(width: 12),
                    const Text('Updating Preview...', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),

        // View Original Floating Button
        Positioned(
          bottom: 16,
          left: 16,
          child: Listener(
            onPointerDown: (_) => setState(() => _showOriginal = true),
            onPointerUp: (_) => setState(() => _showOriginal = false),
            onPointerCancel: (_) => setState(() => _showOriginal = false),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface.withAlpha(200),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.visibility, color: Theme.of(context).primaryColor, size: 14),
                  const SizedBox(width: 6),
                  const Text('Original', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }


}

class PerformanceOverlay extends ConsumerWidget {
  const PerformanceOverlay({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics = ref.watch(performanceProvider);
    final editorState = ref.watch(editorProvider);
    final memoryMb = ref.read(performanceProvider.notifier).getCurrentMemoryMb();
    final peakMemoryMb = ref.read(performanceProvider.notifier).getPeakMemoryMb();
    final logActive = EditorTelemetry.instance.isActive;

    return Container(
      color: Colors.black.withAlpha(200),
      padding: const EdgeInsets.all(8),
      height: 155,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('DEBUG METRICS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green)),
                Text('Opts: ${metrics.optimizationCount} | Hits: ${metrics.cacheHits} (${metrics.cacheHitRatio}%)', style: const TextStyle(fontSize: 9, color: Colors.white70)),
                Text('Last Opt: ${metrics.lastOptimizationTimeMs}ms', style: const TextStyle(fontSize: 9, color: Colors.white70)),
                Text('Last Export: ${metrics.lastExportTimeMs}ms', style: const TextStyle(fontSize: 9, color: Colors.white70)),
                Text('Memory: ${memoryMb}MB (Peak: ${peakMemoryMb}MB)', style: const TextStyle(fontSize: 9, color: Colors.white70)),
                const SizedBox(height: 2),
                Text('Cache: ${metrics.cacheEntries} entries, ${metrics.cacheMemoryMb}MB', style: const TextStyle(fontSize: 9, color: Colors.cyanAccent)),
                Text('History: ${editorState.history.length} snaps (idx: ${editorState.historyIndex})', style: const TextStyle(fontSize: 9, color: Colors.cyanAccent)),
                Text('Log: ${logActive ? "ACTIVE" : "OFF"}', style: TextStyle(fontSize: 9, color: logActive ? Colors.greenAccent : Colors.red)),
              ],
            ),
          ),
          Container(width: 1, color: Colors.grey.withAlpha(100)),
          const SizedBox(width: 8),
          Expanded(
            flex: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('RECENT ACTIONS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.green)),
                ...metrics.renderReasons.take(6).map((r) => Text(r, style: const TextStyle(fontSize: 9, color: Colors.white70), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
