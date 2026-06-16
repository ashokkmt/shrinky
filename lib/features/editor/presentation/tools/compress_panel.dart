import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_telemetry.dart';
import 'package:shrinky/src/rust/api/editor.dart';
import 'package:shrinky/core/config/build_capabilities.dart';

class CompressPanel extends ConsumerWidget {
  const CompressPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorProvider);
    final compressState = state.workingSnapshot?.compressState;
    if (compressState == null) return const SizedBox.shrink();

    final isTargetSize = compressState.exportMode == ExportMode.targetSize;
    final activeCodec = isTargetSize 
        ? compressState.targetSizeSettings.codec 
        : compressState.qualitySettings.codec;

    final isPng = activeCodec == ImageCodec.oxiPng;

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Format Selector
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Compress',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                DropdownButton<ImageCodec>(
                  value: activeCodec,
                  dropdownColor: const Color(0xFF161B22),
                  underline: const SizedBox(),
                  items: [
                    const DropdownMenuItem(
                      value: ImageCodec.mozJpeg,
                      child: Text('JPEG'),
                    ),
                    if (BuildCapabilities.supportsExperimentalCodecs) ...[
                      const DropdownMenuItem(
                        value: ImageCodec.oxiPng,
                        child: Text('PNG (Experimental)'),
                      ),
                      const DropdownMenuItem(
                        value: ImageCodec.webP,
                        child: Text('WebP (Experimental)'),
                      ),
                      const DropdownMenuItem(
                        value: ImageCodec.avif,
                        child: Text('AVIF (Experimental)'),
                      ),
                    ],
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      final newQ = compressState.qualitySettings.copyWith(codec: val);
                      final newT = compressState.targetSizeSettings.copyWith(codec: val);
                      final newState = compressState.copyWith(
                        qualitySettings: newQ,
                        targetSizeSettings: newT,
                      );
                      ref.read(editorProvider.notifier).updateCompressState(newState);
                      ref.read(editorProvider.notifier).submitExportSettings(newState, reason: "Codec Changed");
                    }
                  },
                ),
              ],
            ),

            // Modes (Quality / Target Size)
            if (!isPng) ...[
              Center(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF25293C),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                           EditorTelemetry.instance.logModeSwitch(panel: 'compress', from: 'targetSize', to: 'quality');
                           final newState = compressState.copyWith(exportMode: ExportMode.quality);
                           ref.read(editorProvider.notifier).updateCompressState(newState);
                        },
                        child: Container(
                          width: 140,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: !isTargetSize
                                ? Theme.of(context).colorScheme.secondary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Quality',
                            style: TextStyle(
                              color: !isTargetSize
                                  ? Colors.white
                                  : const Color(0xFFA3ADC2),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                           EditorTelemetry.instance.logModeSwitch(panel: 'compress', from: 'quality', to: 'targetSize');
                           final newState = compressState.copyWith(exportMode: ExportMode.targetSize);
                           ref.read(editorProvider.notifier).updateCompressState(newState);
                        },
                        child: Container(
                          width: 140,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: isTargetSize
                                ? Theme.of(context).colorScheme.secondary
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Target Size',
                            style: TextStyle(
                              color: isTargetSize
                                  ? Colors.white
                                  : const Color(0xFFA3ADC2),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],

            // Dynamic Content based on Format and Mode
            _buildSettingsContent(context, ref, compressState, isTargetSize, activeCodec),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsContent(
    BuildContext context,
    WidgetRef ref,
    CompressState compressState,
    bool isTargetSize,
    ImageCodec activeCodec,
  ) {
    if (activeCodec == ImageCodec.oxiPng) {
      final bool reducePalette = isTargetSize ? compressState.targetSizeSettings.reducePalette : compressState.qualitySettings.reducePalette;
      final int effort = isTargetSize ? compressState.targetSizeSettings.effort : compressState.qualitySettings.effort;
      
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blueAccent.withAlpha(26),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blueAccent.withAlpha(76)),
            ),
            child: const Text(
              'PNG uses lossless compression.\nImage quality remains unchanged.\nOnly optimization techniques are applied.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          _buildToggle(
            ref,
            compressState,
            'Reduce Palette',
            reducePalette,
            (val) {
               if (isTargetSize) {
                 return compressState.copyWith(targetSizeSettings: compressState.targetSizeSettings.copyWith(reducePalette: val));
               } else {
                 return compressState.copyWith(qualitySettings: compressState.qualitySettings.copyWith(reducePalette: val));
               }
            },
          ),
          _buildEffortSlider(ref, compressState, effort, (val) {
               if (isTargetSize) {
                 return compressState.copyWith(targetSizeSettings: compressState.targetSizeSettings.copyWith(effort: val));
               } else {
                 return compressState.copyWith(qualitySettings: compressState.qualitySettings.copyWith(effort: val));
               }
          }),
        ],
      );
    }

    if (isTargetSize) {
      final settings = compressState.targetSizeSettings;
      final isCustom = settings.isCustomMode;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Target Size Presets',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildTargetChip(context, ref, compressState, 30, '30 KB'),
              _buildTargetChip(context, ref, compressState, 200, '200 KB'),
              _buildTargetChip(context, ref, compressState, 500, '500 KB'),
              ChoiceChip(
                label: const Text('Custom'),
                selected: isCustom,
                showCheckmark: false,
                selectedColor: Theme.of(context).colorScheme.secondary,
                backgroundColor: Colors.transparent,
                side: BorderSide(color: Theme.of(context).dividerColor),
                labelStyle: TextStyle(
                  color: isCustom ? Colors.white : const Color(0xFFA3ADC2),
                ),
                onSelected: (val) {
                  if (val) {
                    final newState = compressState.copyWith(
                      targetSizeSettings: compressState.targetSizeSettings.copyWith(
                        clearTargetSize: true,
                        isCustomMode: true,
                      ),
                    );
                    ref.read(editorProvider.notifier).updateCompressState(newState);
                    // No need to submit immediately for switching to custom, let user type
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Always show custom input if "Custom" is selected
          if (isCustom)
            _CustomTargetSizeInput(
              compressState: compressState,
              ref: ref,
              isCustom: isCustom,
            ),
        ],
      );
    }

    // Normal Quality Mode
    final settings = compressState.qualitySettings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (settings.codec != ImageCodec.oxiPng) ...[
          _QualitySlider(
            initialValue: settings.quality,
            onChanged: (val) {
              final newState = compressState.copyWith(
                qualitySettings: compressState.qualitySettings.copyWith(quality: val),
              );
              ref.read(editorProvider.notifier).updateCompressState(newState);
            },
            onChangeEnd: (val) {
              final newState = compressState.copyWith(
                qualitySettings: compressState.qualitySettings.copyWith(quality: val),
              );
              ref.read(editorProvider.notifier).submitExportSettings(newState, reason: "Quality Changed");
            },
          ),
        ],

        if (settings.codec == ImageCodec.webP)
          Transform.translate(
            offset: const Offset(0, -8),
            child: _buildToggle(
              ref,
              compressState,
              'Lossless',
              settings.lossless,
              (val) => compressState.copyWith(
                qualitySettings: compressState.qualitySettings.copyWith(lossless: val),
              ),
            ),
          ),

        if (settings.codec == ImageCodec.avif) ...[
          Transform.translate(
            offset: const Offset(0, -8),
            child: _buildEffortSlider(ref, compressState, settings.effort, (val) {
                 return compressState.copyWith(qualitySettings: compressState.qualitySettings.copyWith(effort: val));
            }),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.amber.withAlpha(26),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.withAlpha(76)),
            ),
            child: const Text(
              'AVIF provides the smallest file sizes but may take longer to encode.',
              style: TextStyle(color: Colors.amber, fontSize: 12),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildToggle(
    WidgetRef ref,
    CompressState compressState,
    String label,
    bool value,
    CompressState Function(bool) updater,
  ) {
    return SwitchListTile(
      title: Text(
        label,
        style: const TextStyle(color: Colors.white70, fontSize: 14),
      ),
      value: value,
      contentPadding: EdgeInsets.zero,
      activeTrackColor: Colors.cyanAccent,
      onChanged: (val) {
        final newState = updater(val);
        ref.read(editorProvider.notifier).updateCompressState(newState);
        ref.read(editorProvider.notifier).submitExportSettings(newState, reason: "Toggle $label");
      },
    );
  }

  Widget _buildEffortSlider(
    WidgetRef ref, 
    CompressState compressState,
    int currentEffort,
    CompressState Function(int) updater,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Transform.translate(
          offset: const Offset(0, 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Compression Effort',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              Text(
                '$currentEffort',
                style: const TextStyle(
                  color: Colors.cyanAccent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Slider(
          value: currentEffort.toDouble(),
          min: 0,
          max: 9,
          divisions: 9,
          activeColor: Colors.cyanAccent,
          onChanged: (val) {
             // UI only
             final newState = updater(val.toInt());
             ref.read(editorProvider.notifier).updateCompressState(newState);
          },
          onChangeEnd: (val) {
             final newState = updater(val.toInt());
             ref.read(editorProvider.notifier).submitExportSettings(newState, reason: "Effort Changed");
          },
        ),
      ],
    );
  }

  Widget _buildTargetChip(
    BuildContext context,
    WidgetRef ref,
    CompressState compressState,
    int kb,
    String label,
  ) {
    final isSelected = compressState.targetSizeSettings.targetSizeKb == kb;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      selectedColor: Theme.of(context).colorScheme.secondary,
      backgroundColor: Colors.transparent,
      side: BorderSide(color: Theme.of(context).dividerColor),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : const Color(0xFFA3ADC2),
      ),
      onSelected: (val) {
        if (val) {
          final newState = compressState.copyWith(
            targetSizeSettings: compressState.targetSizeSettings.copyWith(
              targetSizeKb: kb,
              isCustomMode: false,
            ),
          );
          ref.read(editorProvider.notifier).updateCompressState(newState);
          ref.read(editorProvider.notifier).submitExportSettings(newState, reason: "Preset Selected");
        }
      },
    );
  }
}

class _QualitySlider extends StatefulWidget {
  final double initialValue;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  const _QualitySlider({
    required this.initialValue,
    required this.onChanged,
    required this.onChangeEnd,
  });

  @override
  State<_QualitySlider> createState() => _QualitySliderState();
}

class _QualitySliderState extends State<_QualitySlider> {
  late double _currentValue;

  @override
  void initState() {
    super.initState();
    _currentValue = widget.initialValue;
  }

  @override
  void didUpdateWidget(covariant _QualitySlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue) {
      _currentValue = widget.initialValue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Quality', style: TextStyle(color: Colors.white70)),
              Text(
                '${_currentValue.round()}',
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        Slider(
          value: _currentValue,
          min: 1,
          max: 100,
          activeColor: Theme.of(context).primaryColor,
          onChanged: (val) {
            setState(() {
              _currentValue = val;
            });
            widget.onChanged(val);
          },
          onChangeEnd: (val) {
            widget.onChangeEnd(val);
          },
        ),
      ],
    );
  }
}

class _CustomTargetSizeInput extends StatefulWidget {
  final CompressState compressState;
  final WidgetRef ref;
  final bool isCustom;

  const _CustomTargetSizeInput({
    required this.compressState,
    required this.ref,
    required this.isCustom,
  });

  @override
  State<_CustomTargetSizeInput> createState() => _CustomTargetSizeInputState();
}

class _CustomTargetSizeInputState extends State<_CustomTargetSizeInput> {
  late TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  int? _lastCommittedKb;

  @override
  void initState() {
    super.initState();
    _lastCommittedKb = widget.isCustom && widget.compressState.targetSizeSettings.targetSizeKb != null
        ? widget.compressState.targetSizeSettings.targetSizeKb
        : null;
        
    _controller = TextEditingController(
      text: _lastCommittedKb != null ? _lastCommittedKb.toString() : '',
    );

    _focusNode.addListener(() {
      if (_focusNode.hasFocus) {
        EditorTelemetry.instance.logTargetSizeInputFocus(hasFocus: true);
      } else {
        EditorTelemetry.instance.logTargetSizeInputFocus(hasFocus: false);
        _submit();
      }
    });
  }

  void _submit() {
    final kb = int.tryParse(_controller.text);
    if (kb != null && kb > 0 && kb != _lastCommittedKb) {
      _lastCommittedKb = kb;
      final newState = widget.compressState.copyWith(
        targetSizeSettings: widget.compressState.targetSizeSettings.copyWith(targetSizeKb: kb),
      );
      EditorTelemetry.instance.logTargetSizeValueCommitted(kb: kb);
      widget.ref.read(editorProvider.notifier).submitExportSettings(newState, reason: "Custom Target Size Applied");
    }
  }

  @override
  void didUpdateWidget(covariant _CustomTargetSizeInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isCustom && widget.compressState.targetSizeSettings.targetSizeKb != null) {
      if (!_focusNode.hasFocus && _controller.text != widget.compressState.targetSizeSettings.targetSizeKb.toString()) {
        _controller.text = widget.compressState.targetSizeSettings.targetSizeKb.toString();
      }
    } else if (!widget.isCustom && oldWidget.isCustom) {
      _controller.clear();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Custom Size',
          style: TextStyle(color: Colors.white70, fontSize: 12),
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
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: 'Enter KB',
                    hintStyle: TextStyle(color: Colors.white38),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (val) {
                    EditorTelemetry.instance.logTargetSizeValueChanged(val: val);
                    final kb = int.tryParse(val);
                    final newState = widget.compressState.copyWith(
                      targetSizeSettings: widget.compressState.targetSizeSettings.copyWith(
                        targetSizeKb: kb,
                        clearTargetSize: kb == null,
                      ),
                    );
                    widget.ref.read(editorProvider.notifier).updateCompressState(newState);
                  },
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: 16.0),
                child: Text('KB', style: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
