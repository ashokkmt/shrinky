import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_telemetry.dart';
import 'package:shrinky/src/rust/api/editor.dart';

class ResizePanel extends ConsumerStatefulWidget {
  const ResizePanel({super.key});

  @override
  ConsumerState<ResizePanel> createState() => _ResizePanelState();
}

class _ResizePanelState extends ConsumerState<ResizePanel> {
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  final _percentController = TextEditingController();
  
  final _widthFocus = FocusNode();
  final _heightFocus = FocusNode();
  final _percentFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncControllers();
    });
  }

  void _syncControllers() {
    final resizeState = ref.read(editorProvider).workingSnapshot?.resizeState;
    if (resizeState == null) return;
    
    if (!_widthFocus.hasFocus) {
      _widthController.text = resizeState.pixelSettings.widthText;
    }
    if (!_heightFocus.hasFocus) {
      _heightController.text = resizeState.pixelSettings.heightText;
    }
    if (!_percentFocus.hasFocus) {
      _percentController.text = resizeState.percentageSettings.percentText;
    }
  }

  @override
  void dispose() {
    _widthController.dispose();
    _heightController.dispose();
    _percentController.dispose();
    _widthFocus.dispose();
    _heightFocus.dispose();
    _percentFocus.dispose();
    super.dispose();
  }

  ResizeState get _resizeState => ref.read(editorProvider).workingSnapshot?.resizeState ?? const ResizeState();


  void _updateState(ResizeState newState) {
    ref.read(editorProvider.notifier).updateResizeState(newState);
  }

  /// Returns the current full-resolution dimensions of the image
  /// after all committed operations, calculated mathematically.
  /// This avoids reading proxy image dimensions from the engine.
  (int, int) _getCurrentDimensions() {
    final editorState = ref.read(editorProvider);
    final dims = EditorEngine.calculateDimensions(
      originalWidth: editorState.originalWidth ?? 0,
      originalHeight: editorState.originalHeight ?? 0,
      operations: editorState.workingSnapshot?.operations ?? [],
    );
    return (dims.$1, dims.$2);
  }

  void _applyResize(int width, int height, ResizeState newState, String reason) {
    ref.read(editorProvider.notifier).addOperations(
      [EditOperation.resize(width: width, height: height)],
      newResizeState: newState,
      reason: reason,
    );
  }

  // ---- Logic ----

  void _submitPixelResize() {
    final pSettings = _resizeState.pixelSettings;
    final w = int.tryParse(pSettings.widthText);
    final h = int.tryParse(pSettings.heightText);

    if (w != null && w > 0 && h != null && h > 0) {
      _applyResize(w, h, _resizeState, "Manual Pixel Resize");
    }
  }

  void _submitPercentResize() {
    final pctSettings = _resizeState.percentageSettings;
    final p = int.tryParse(pctSettings.percentText);

    if (p != null && p > 0) {
      final (oldW, oldH) = _getCurrentDimensions();
      final w = (oldW * p / 100).round();
      final h = (oldH * p / 100).round();
      _applyResize(w, h, _resizeState, "Manual Percent Resize");
    }
  }

  void _onWidthChanged(String val) {
    var pSettings = _resizeState.pixelSettings.copyWith(widthText: val, clearPreset: true);

    if (pSettings.aspectLocked) {
      final (oldW, oldH) = _getCurrentDimensions();
      final inputW = int.tryParse(val);
      if (inputW != null && inputW > 0 && oldW > 0) {
        final newH = (inputW * oldH / oldW).round();
        pSettings = pSettings.copyWith(heightText: newH.toString());
      } else {
        pSettings = pSettings.copyWith(heightText: '');
      }
    }
    _updateState(_resizeState.copyWith(pixelSettings: pSettings));
  }

  void _onHeightChanged(String val) {
    var pSettings = _resizeState.pixelSettings.copyWith(heightText: val, clearPreset: true);

    if (pSettings.aspectLocked) {
      final (oldW, oldH) = _getCurrentDimensions();
      final inputH = int.tryParse(val);
      if (inputH != null && inputH > 0 && oldH > 0) {
        final newW = (inputH * oldW / oldH).round();
        pSettings = pSettings.copyWith(widthText: newW.toString());
      } else {
        pSettings = pSettings.copyWith(widthText: '');
      }
    }
    _updateState(_resizeState.copyWith(pixelSettings: pSettings));
  }

  void _onPercentChanged(String val) {
    var pctSettings = _resizeState.percentageSettings.copyWith(percentText: val, clearPreset: true);
    _updateState(_resizeState.copyWith(percentageSettings: pctSettings));
  }

  void _onPixelPresetTapped(String id, int width, int height) {
    final pSettings = _resizeState.pixelSettings.copyWith(
      activePresetId: id,
      widthText: width.toString(),
      heightText: height.toString(),
    );
    final newState = _resizeState.copyWith(pixelSettings: pSettings);
    _updateState(newState);
    _widthFocus.unfocus();
    _heightFocus.unfocus();
    _applyResize(width, height, newState, "Pixel Preset: $id");
  }

  void _onPercentPresetTapped(String id, double percent) {
    final pctValue = (percent * 100).round();
    final pctSettings = _resizeState.percentageSettings.copyWith(
      activePresetId: id,
      percentText: pctValue.toString(),
    );
    final newState = _resizeState.copyWith(percentageSettings: pctSettings);
    _updateState(newState);
    _percentFocus.unfocus();
    
    final (oldW, oldH) = _getCurrentDimensions();
    final w = (oldW * percent).round();
    final h = (oldH * percent).round();
    _applyResize(w, h, newState, "Percent Preset: $id");
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider);
    final resizeState = state.workingSnapshot?.resizeState ?? const ResizeState();

    _syncControllers();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 16),
          // Mode Toggle
          Center(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF25293C),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ModeButton(
                    title: 'Pixels',
                    isActive: !resizeState.isPercentage,
                    onTap: () {
                      EditorTelemetry.instance.logModeSwitch(panel: 'resize', from: 'percentage', to: 'pixels');
                      _updateState(resizeState.copyWith(isPercentage: false));
                    },
                  ),
                  _ModeButton(
                    title: 'Percentage',
                    isActive: resizeState.isPercentage,
                    onTap: () {
                      EditorTelemetry.instance.logModeSwitch(panel: 'resize', from: 'pixels', to: 'percentage');
                      _updateState(resizeState.copyWith(isPercentage: true));
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          if (resizeState.isPercentage)
            _buildPercentageContent(resizeState.percentageSettings)
          else
            _buildPixelContent(resizeState.pixelSettings),
        ],
      ),
    );
  }

  Widget _buildPixelContent(PixelSettings settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _buildInput(
                label: 'WIDTH',
                controller: _widthController,
                focusNode: _widthFocus,
                suffix: 'px',
                onChanged: _onWidthChanged,
                onSubmitted: (_) => _submitPixelResize(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: IconButton(
                icon: Icon(
                  settings.aspectLocked ? Icons.lock : Icons.lock_open,
                  color: settings.aspectLocked
                      ? Theme.of(context).primaryColor
                      : const Color(0xFFA3ADC2),
                ),
                onPressed: () {
                  final newSettings = settings.copyWith(aspectLocked: !settings.aspectLocked);
                  _updateState(_resizeState.copyWith(pixelSettings: newSettings));
                },
              ),
            ),
            Expanded(
              child: _buildInput(
                label: 'HEIGHT',
                controller: _heightController,
                focusNode: _heightFocus,
                suffix: 'px',
                onChanged: _onHeightChanged,
                onSubmitted: (_) => _submitPixelResize(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'STANDARD SIZES',
          style: TextStyle(
            color: Color(0xFFA3ADC2),
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _buildPresetCard('px1080', 'IG Post', '1080x1080', settings.activePresetId, () => _onPixelPresetTapped('px1080', 1080, 1080)),
              _buildPresetCard('px1920', 'Story', '1080x1920', settings.activePresetId, () => _onPixelPresetTapped('px1920', 1080, 1920)),
              _buildPresetCard('px720', 'YT Thumb', '1280x720', settings.activePresetId, () => _onPixelPresetTapped('px720', 1280, 720)),
              _buildPresetCard('px1440', 'Wallpaper', '1440x2560', settings.activePresetId, () => _onPixelPresetTapped('px1440', 1440, 2560)),
              _buildPresetCard('pxFHD', 'Full HD', '1920x1080', settings.activePresetId, () => _onPixelPresetTapped('pxFHD', 1920, 1080)),
              _buildPresetCard('px4K', '4K UHD', '3840x2160', settings.activePresetId, () => _onPixelPresetTapped('px4K', 3840, 2160)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPercentageContent(PercentageSettings settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _buildInput(
                label: 'PERCENTAGE',
                controller: _percentController,
                focusNode: _percentFocus,
                suffix: '%',
                onChanged: _onPercentChanged,
                onSubmitted: (_) => _submitPercentResize(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'STANDARD SIZES',
          style: TextStyle(
            color: Color(0xFFA3ADC2),
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _buildPresetCard('p25', '25%', 'Quarter', settings.activePresetId, () => _onPercentPresetTapped('p25', 0.25)),
              _buildPresetCard('p50', '50%', 'Half', settings.activePresetId, () => _onPercentPresetTapped('p50', 0.50)),
              _buildPresetCard('p75', '75%', 'Three Qtr', settings.activePresetId, () => _onPercentPresetTapped('p75', 0.75)),
              _buildPresetCard('p100', '100%', 'Original', settings.activePresetId, () => _onPercentPresetTapped('p100', 1.0)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInput({
    required String label,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String suffix,
    required ValueChanged<String> onChanged,
    required ValueChanged<String> onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFFA3ADC2),
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF25293C),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    isDense: true,
                  ),
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 16.0),
                child: Text(suffix, style: const TextStyle(color: Color(0xFFA3ADC2))),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPresetCard(String id, String title, String subtitle, String? activePresetId, VoidCallback onTap) {
    final isSelected = activePresetId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text('$title ($subtitle)'),
        selected: isSelected,
        showCheckmark: false,
        selectedColor: Theme.of(context).colorScheme.secondary,
        backgroundColor: Colors.transparent,
        side: BorderSide(color: Theme.of(context).dividerColor),
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : const Color(0xFFA3ADC2),
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (val) {
          if (val) onTap();
        },
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String title;
  final bool isActive;
  final VoidCallback onTap;

  const _ModeButton({required this.title, required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).colorScheme.secondary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: isActive ? Colors.white : const Color(0xFFA3ADC2),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
