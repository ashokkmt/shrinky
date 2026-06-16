import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/features/editor/presentation/providers/edit_session_provider.dart';
import 'package:shrinky/src/rust/api/editor.dart';

class EditPanel extends ConsumerWidget {
  const EditPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editorState = ref.watch(editorProvider);
    final editState = editorState.workingSnapshot?.editState ?? const EditSessionState();
    final editorNotifier = ref.read(editorProvider.notifier);

    final hasOptions =
        editState.activeSubTool == EditSubTool.crop ||
        editState.activeSubTool == EditSubTool.straighten;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        alignment: hasOptions ? Alignment.topCenter : Alignment.center,
        padding: EdgeInsets.only(top: hasOptions ? 28.0 : 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sub-Tools (Scrollable Icons)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildSubTool(
                    context,
                    Icons.crop,
                    'Crop',
                    EditSubTool.crop,
                    editState,
                    editorNotifier,
                  ),
                  const SizedBox(width: 16),
                  _buildSubTool(
                    context,
                    Icons.rotate_90_degrees_ccw,
                    'Rotate',
                    EditSubTool.rotate,
                    editState,
                    editorNotifier,
                  ),
                  const SizedBox(width: 16),
                  _buildSubTool(
                    context,
                    Icons.flip,
                    'Flip H',
                    EditSubTool.flipH,
                    editState,
                    editorNotifier,
                  ),
                  const SizedBox(width: 16),
                  _buildSubTool(
                    context,
                    Icons.flip_camera_android,
                    'Flip V',
                    EditSubTool.flipV,
                    editState,
                    editorNotifier,
                  ),
                  const SizedBox(width: 16),
                  _buildSubTool(
                    context,
                    Icons.straighten,
                    'Straighten',
                    EditSubTool.straighten,
                    editState,
                    editorNotifier,
                  ),
                ],
              ),
            ),

            // Dynamic Options Area (Only show if a tool has options)
            if (hasOptions)
              Padding(
                padding: const EdgeInsets.only(top: 6.0, bottom: 6.0),
                child: SizedBox(
                  height: 64, // Height for ratio chips or straighten slider
                  child: _buildDynamicOptions(context, editState, editorNotifier),
                ),
              )
            else
              const SizedBox(
                height: 24,
              ), // Keep basic spacing below toolbar if no options
            // Apply / Cancel Actions (Only if pending edits)
            if (editState.hasPendingEdits)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: BorderSide(color: Theme.of(context).dividerColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      onPressed: () {
                        // Cancel pending edits
                        editorNotifier.updateEditState(const EditSessionState());
                        editorNotifier.setCropping(false);
                      },
                      child: const Text(
                        'Cancel',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).primaryColor,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      onPressed: () => _applyEdits(ref, editState, editorNotifier),
                      child: const Text(
                        'Apply',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildSubTool(
    BuildContext context,
    IconData icon,
    String label,
    EditSubTool tool,
    EditSessionState state,
    EditorNotifier notifier,
  ) {
    final isActive = state.activeSubTool == tool;

    return GestureDetector(
      onTap: () {
        var newState = state.copyWith(activeSubTool: tool);
        if (tool == EditSubTool.rotate) {
          newState = newState.copyWith(
            rotateDegrees: (state.rotateDegrees - 90) % 360,
          );
        } else if (tool == EditSubTool.flipH) {
          newState = newState.copyWith(flipH: !state.flipH);
        } else if (tool == EditSubTool.flipV) {
          newState = newState.copyWith(flipV: !state.flipV);
        }
        notifier.updateEditState(newState);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isActive
                  ? Theme.of(context).colorScheme.secondary
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive
                    ? Theme.of(context).colorScheme.secondary
                    : Theme.of(context).dividerColor,
              ),
            ),
            child: Icon(icon, color: isActive ? Colors.white : Colors.white70),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicOptions(
    BuildContext context,
    EditSessionState state,
    EditorNotifier notifier,
  ) {
    switch (state.activeSubTool) {
      case EditSubTool.crop:
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildRatioButton(context, 'Free', state.activeRatio, state, notifier),
                _buildRatioButton(context, '1:1', state.activeRatio, state, notifier),
                _buildRatioButton(context, '4:3', state.activeRatio, state, notifier),
                _buildRatioButton(context, '16:9', state.activeRatio, state, notifier),
                _buildRatioButton(context, '3:2', state.activeRatio, state, notifier),
              ],
            ),
          ),
        );
      case EditSubTool.straighten:
        return Row(
          children: [
            const SizedBox(width: 8),
            Text(
              '${state.straightenDegrees.toStringAsFixed(1)}°',
              style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: Theme.of(context).primaryColor,
                  inactiveTrackColor: Theme.of(context).dividerColor,
                  thumbColor: Theme.of(context).primaryColor,
                  overlayColor: Theme.of(context).primaryColor.withAlpha(40),
                  trackHeight: 2,
                ),
                child: Slider(
                  value: state.straightenDegrees,
                  min: -45.0,
                  max: 45.0,
                  divisions: 90,
                  onChanged: (val) {
                    notifier.updateEditState(state.copyWith(straightenDegrees: val));
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildRatioButton(
    BuildContext context,
    String label,
    String currentRatio,
    EditSessionState state,
    EditorNotifier notifier,
  ) {
    final isSelected = currentRatio == label;
    return GestureDetector(
      onTap: () {
        notifier.updateEditState(state.copyWith(activeRatio: label));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.secondary
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : const Color(0xFFA3ADC2),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Future<void> _applyEdits(WidgetRef ref, EditSessionState state, EditorNotifier notifier) async {
    final ops = <EditOperation>[];

    double totalRotate = state.rotateDegrees;
    if (totalRotate != 0.0) {
      ops.add(EditOperation.rotate(degrees: totalRotate.round()));
    }

    if (state.flipH || state.flipV) {
      ops.add(EditOperation.flip(horizontal: state.flipH, vertical: state.flipV));
    }
    
    if (state.straightenDegrees != 0.0) {
      ops.add(EditOperation.straighten(degrees: state.straightenDegrees));
    }

    // Calculate the current full-res logical dimensions of the image
    final editorState = ref.read(editorProvider);
    final dims = EditorEngine.calculateDimensions(
      originalWidth: editorState.originalWidth ?? 0,
      originalHeight: editorState.originalHeight ?? 0,
      operations: [...(editorState.workingSnapshot?.operations ?? []), ...ops],
    );
    int w = dims.$1;
    int h = dims.$2;

    final transformController = ref.read(editTransformProvider);
    Matrix4 inv = Matrix4.tryInvert(transformController.value) ?? Matrix4.identity();

    double layoutW = state.layoutWidth;
    double layoutH = state.layoutHeight;

    if (layoutW > 0 && layoutH > 0) {
      Rect viewportCrop = Rect.fromLTWH(
        state.cropRect.left * layoutW,
        state.cropRect.top * layoutH,
        state.cropRect.width * layoutW,
        state.cropRect.height * layoutH,
      );

      Offset tl = MatrixUtils.transformPoint(inv, viewportCrop.topLeft);
      Offset br = MatrixUtils.transformPoint(inv, viewportCrop.bottomRight);

      int px = (tl.dx / layoutW * w).round();
      int py = (tl.dy / layoutH * h).round();
      int pw = ((br.dx - tl.dx) / layoutW * w).round();
      int ph = ((br.dy - tl.dy) / layoutH * h).round();

      if (px < 0) {
        pw += px;
        px = 0;
      }
      if (py < 0) {
        ph += py;
        py = 0;
      }
      if (px + pw > w) {
        pw = w - px;
      }
      if (py + ph > h) {
        ph = h - py;
      }

      // ONLY add crop if it's materially different from the full image dimensions
      if (pw > 0 && ph > 0 && (px > 0 || py > 0 || pw < w || ph < h)) {
        ops.add(EditOperation.crop(x: px, y: py, width: pw, height: ph));
      }
    }

    if (ops.isNotEmpty) {
      await notifier.addOperations(ops, newEditState: const EditSessionState(), reason: "Applied Edits");
    }

    notifier.setCropping(false);
    ref.read(editTransformProvider.notifier).reset();
  }
}
