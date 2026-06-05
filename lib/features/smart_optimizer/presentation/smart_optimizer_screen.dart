import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'smart_optimizer_controller.dart';
import '../../../shared/widgets/file_picker_widget.dart';
import '../../../shared/utils/file_utils.dart';
import '../../../shared/widgets/comparison_card.dart';
import '../../../shared/widgets/crop_component/embedded_crop_widget.dart';
import '../../../shared/models/processing_result.dart';
import '../../../shared/widgets/error_message_widget.dart';
import '../../../shared/widgets/processing_progress_widget.dart';
import 'package:flutter/services.dart';

class SmartOptimizerScreen extends ConsumerStatefulWidget {
  const SmartOptimizerScreen({super.key});

  @override
  ConsumerState<SmartOptimizerScreen> createState() => _SmartOptimizerScreenState();
}

class _SmartOptimizerScreenState extends ConsumerState<SmartOptimizerScreen> {
  bool _isCropping = false;
  bool _isCustomMode = false;
  late final TextEditingController _customSizeController;

  @override
  void initState() {
    super.initState();
    final state = ref.read(smartOptimizerControllerProvider);
    _customSizeController = TextEditingController(text: state.targetSizeKB.toString());
  }

  @override
  void dispose() {
    _customSizeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(smartOptimizerControllerProvider);
    final controller = ref.read(smartOptimizerControllerProvider.notifier);

    final hasFiles = state.selectedPaths.isNotEmpty;
    final hasUnsavedResults = state.results.isNotEmpty;
    final isProcessing = state.isProcessing;

    ref.listen(smartOptimizerControllerProvider, (previous, next) {
      if (previous?.targetSizeKB != next.targetSizeKB && next.targetSizeKB.toString() != _customSizeController.text) {
        _customSizeController.text = next.targetSizeKB.toString();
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
      appBar: AppBar(title: const Text('Smart Optimizer')),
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
        : Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            FilePickerWidget(
              allowMultiple: false, // Smart Optimizer supports single image only
              onFilesSelected: (paths) {
                controller.setFiles(paths);
              },
            ),
            if (hasFiles) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Image selected',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: isProcessing ? null : () {
                      setState(() => _isCropping = true);
                    },
                    icon: const Icon(Icons.crop),
                    label: const Text('Crop'),
                  ),
                ],
              ),
            ],
            
            const SizedBox(height: 16),
            const Text('Target Size:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ...[20, 50, 100, 200, 500, 1024].map((size) {
                  return ChoiceChip(
                    label: Text(size == 1024 ? '1 MB' : '$size KB'),
                    selected: !_isCustomMode && state.targetSizeKB == size,
                    onSelected: state.isProcessing ? null : (selected) {
                      if (selected) {
                        setState(() => _isCustomMode = false);
                        controller.setTargetSize(size);
                      }
                    },
                  );
                }),
                ChoiceChip(
                  label: const Text('Custom'),
                  selected: _isCustomMode,
                  onSelected: state.isProcessing ? null : (selected) {
                    if (selected) {
                      setState(() => _isCustomMode = true);
                    }
                  },
                ),
              ],
            ),
            if (_isCustomMode) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _customSizeController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Target Size (KB)',
                  border: OutlineInputBorder(),
                  suffixText: 'KB',
                ),
                onChanged: (val) {
                  final size = int.tryParse(val);
                  if (size != null && size > 0) {
                    controller.setTargetSize(size);
                  }
                },
              ),
            ],

            if (state.isPreviewing)
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.previewResult != null && !state.isProcessing && state.results.isEmpty) ...[
              const SizedBox(height: 16),
              if (state.previewResult!.outputPath != null)
                Expanded(
                  child: Image.file(
                    File(state.previewResult!.outputPath!),
                    fit: BoxFit.contain,
                  ),
                ),
            ] else ...[
              const Spacer(),
            ],

            if (state.errorMessage != null) ...[
              const SizedBox(height: 16),
              ErrorMessageWidget(errorMessage: state.errorMessage!),
            ],

            if (state.isProcessing) ...[
              ProcessingProgressWidget(
                completedProgress: state.progress,
                totalItems: state.selectedPaths.length,
                statusText: state.selectedPaths.length > 1 ? 'Optimizing batch (${state.selectedPaths.length} items)...' : 'Optimizing size...',
              ),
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
                  newFormat: state.previewFinalFormat ?? '',
                );
              }),
              const SizedBox(height: 8),
              if (state.previewOptimizationMethod != null)
                Text(
                  'Method: ${state.previewOptimizationMethod}', 
                  style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 16),
            ],

            ElevatedButton(
              onPressed: (state.selectedPaths.isEmpty || state.isProcessing)
                  ? null
                  : () => controller.processImages(),
              child: const Text('Optimize to Target Size'),
            ),

            if (state.results.isNotEmpty && !state.isProcessing) ...[
              const SizedBox(height: 16),
              Builder(
                builder: (context) {
                  return const Text(
                    'Optimization Complete',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  );
                },
              ),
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
                              SnackBar(content: Text('Saved ${validPaths.length} images')),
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
    ));
  }
}
