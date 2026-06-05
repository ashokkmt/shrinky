import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'resizer_controller.dart';
import '../../../shared/widgets/file_picker_widget.dart';
import '../../../shared/utils/file_utils.dart';
import '../../../shared/widgets/comparison_card.dart';
import '../../../shared/widgets/crop_component/embedded_crop_widget.dart';
import '../../../shared/models/processing_result.dart';
import '../../../shared/widgets/error_message_widget.dart';
import '../../../shared/widgets/processing_progress_widget.dart';
import 'package:path/path.dart' as path;

class ResizerScreen extends ConsumerStatefulWidget {
  const ResizerScreen({super.key});

  @override
  ConsumerState<ResizerScreen> createState() => _ResizerScreenState();
}

class _ResizerScreenState extends ConsumerState<ResizerScreen> {
  bool _isCropping = false;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;

  @override
  void initState() {
    super.initState();
    final state = ref.read(resizerControllerProvider);
    _widthController = TextEditingController(text: state.targetWidth.toString());
    _heightController = TextEditingController(text: state.targetHeight.toString());
  }

  @override
  void dispose() {
    _widthController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(resizerControllerProvider);
    final controller = ref.read(resizerControllerProvider.notifier);

    final hasFiles = state.selectedPaths.isNotEmpty;
    final hasUnsavedResults = state.results.isNotEmpty;
    final isProcessing = state.isProcessing;

    ref.listen(resizerControllerProvider, (previous, next) {
      if (previous?.targetWidth != next.targetWidth && next.targetWidth.toString() != _widthController.text) {
        _widthController.text = next.targetWidth.toString();
      }
      if (previous?.targetHeight != next.targetHeight && next.targetHeight.toString() != _heightController.text) {
        _heightController.text = next.targetHeight.toString();
      }
    });

    return PopScope(
      canPop: !(isProcessing || hasUnsavedResults),
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        final String title = isProcessing ? 'Cancel Processing?' : 'Discard Results?';
        final String content = isProcessing 
            ? 'Processing is still running.\n\nLeaving now will cancel the operation.\nDo you want to leave?'
            : 'You have generated results that have not been saved.\n\nLeaving now will discard them.\nDo you want to leave?';

        final bool shouldPop = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(content),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Stay'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Leave'),
              ),
            ],
          ),
        ) ?? false;

        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
      appBar: AppBar(title: const Text('Resizer')),
      body: _isCropping && hasFiles
        ? Padding(
            padding: const EdgeInsets.all(16.0),
            child: EmbeddedCropWidget(
              sourcePath: state.croppedPath ?? state.selectedPaths.first,
              onCropApplied: (path) {
                controller.setCroppedPath(path);
                setState(() => _isCropping = false);
              },
              onCancel: () {
                setState(() => _isCropping = false);
              },
            ),
          )
        : SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
              Row(
                children: [
                  Expanded(
                    child: FilePickerWidget(
                      allowMultiple: true,
                      onFilesSelected: (paths) {
                        controller.setFiles(paths);
                      },
                    ),
                  ),
                ],
              ),
              if (hasFiles) ...[
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Selected: ${state.selectedPaths.length} images',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (state.selectedPaths.length == 1)
                      OutlinedButton.icon(
                        onPressed: isProcessing ? null : () {
                          setState(() => _isCropping = true);
                        },
                        icon: const Icon(Icons.crop),
                        label: const Text('Crop'),
                      ),
                  ],
                ),
                if (state.originalAspectRatio != null)
                  Text('Original aspect ratio loaded.', style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ],

              const SizedBox(height: 16),
              const Text('Target Dimensions:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _widthController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Width',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (val) {
                        final width = int.tryParse(val);
                        if (width != null) {
                          controller.setWidth(width);
                        }
                      },
                    ),
                  ),
                  IconButton(
                    icon: Icon(state.keepAspectRatio ? Icons.link : Icons.link_off),
                    onPressed: () => controller.toggleAspectRatio(!state.keepAspectRatio),
                    tooltip: 'Keep Aspect Ratio',
                  ),
                  Expanded(
                    child: TextField(
                      controller: _heightController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Height',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (val) {
                        final height = int.tryParse(val);
                        if (height != null) {
                          controller.setHeight(height);
                        }
                      },
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 16),
              const Text('Presets:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('512x512'),
                    onPressed: () => controller.setPreset(512, 512),
                  ),
                  ActionChip(
                    label: const Text('720p'),
                    onPressed: () => controller.setPreset(1280, 720),
                  ),
                  ActionChip(
                    label: const Text('1080p'),
                    onPressed: () => controller.setPreset(1920, 1080),
                  ),
                ],
              ),

              if (state.isPreviewing)
                const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.previewResult != null && !state.isProcessing && state.results.isEmpty) ...[
                const SizedBox(height: 16),
                if (state.previewResult!.outputPath != null)
                  SizedBox(
                    height: 200,
                    child: Image.file(
                      File(state.previewResult!.outputPath!),
                      fit: BoxFit.contain,
                    ),
                  ),
              ],

              if (state.errorMessage != null) ...[
                const SizedBox(height: 16),
                ErrorMessageWidget(errorMessage: state.errorMessage!),
              ],

              if (state.isProcessing) ...[
                const SizedBox(height: 16),
                ProcessingProgressWidget(
                  completedProgress: state.progress,
                  totalItems: state.selectedPaths.length,
                  statusText: state.selectedPaths.length > 1 ? 'Resizing batch (${state.selectedPaths.length} items)...' : 'Resizing image...',
                ),
              ],

              if (state.results.isNotEmpty && !state.isProcessing) ...[
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    final processedCount = state.results.where((r) => r.success).length;
                    return Text(
                      'Processed: $processedCount images',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],

              if (hasFiles && (state.previewResult != null || state.results.isNotEmpty)) ...[
                Builder(builder: (context) {
                  final displayResult = state.results.isNotEmpty 
                      ? state.results.cast<ProcessingResult?>().firstWhere((r) => r != null && r.success, orElse: () => null)
                      : state.previewResult;
                  
                  if (displayResult == null) return const SizedBox.shrink();
                  
                  return ComparisonCard(
                    originalSize: displayResult.originalSize,
                    newSize: displayResult.newSize,
                    originalFormat: path.extension(state.selectedPaths.first).replaceAll('.', ''),
                    newFormat: path.extension(displayResult.outputPath ?? state.selectedPaths.first).replaceAll('.', ''),
                    originalDimensions: null, // Could add from originalAspectRatio if needed
                    newDimensions: '${state.targetWidth} x ${state.targetHeight}',
                  );
                }),
                const SizedBox(height: 16),
              ],

              ElevatedButton(
                onPressed: (state.selectedPaths.isEmpty || state.isProcessing)
                    ? null
                    : () => controller.processImages(),
                child: const Text('Resize'),
              ),

              if (state.results.isNotEmpty && !state.isProcessing) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          final validPaths = state.results
                              .where((r) => r.success && r.outputPath != null)
                              .map((r) => r.outputPath!)
                              .toList();
                          if (validPaths.isNotEmpty) {
                            await FileUtils.saveFilesToDownloads(validPaths);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Saved ${validPaths.length} images to Gallery')),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.save),
                        label: const Text('Save'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final validPaths = state.results
                              .where((r) => r.success && r.outputPath != null)
                              .map((r) => r.outputPath!)
                              .toList();
                          if (validPaths.isNotEmpty) {
                            FileUtils.shareFiles(validPaths);
                          }
                        },
                        icon: const Icon(Icons.share),
                        label: const Text('Share'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ));
  }
}
