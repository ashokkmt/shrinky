import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'compressor_controller.dart';
import '../../../shared/widgets/file_picker_widget.dart';
import '../../../shared/utils/file_utils.dart';
import '../../../shared/widgets/comparison_card.dart';
import '../../../shared/models/processing_result.dart';
import '../../../shared/widgets/error_message_widget.dart';
import '../../../shared/widgets/processing_progress_widget.dart';
import 'package:path/path.dart' as path;

class CompressorScreen extends ConsumerWidget {
  const CompressorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(compressorControllerProvider);
    final controller = ref.read(compressorControllerProvider.notifier);

    final hasFiles = state.selectedPaths.isNotEmpty;

    final hasUnsavedResults = state.results.isNotEmpty;
    final isProcessing = state.isProcessing;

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
      appBar: AppBar(title: const Text('Compressor')),
      body: Padding(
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
              Text(
                'Selected: ${state.selectedPaths.length} images',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if (state.hasPng && !state.isOnlyPng)
                const Padding(
                  padding: EdgeInsets.only(top: 8.0),
                  child: Text(
                    'Note: PNG files in this batch will be optimized losslessly. Quality slider only applies to JPG/WEBP.',
                    style: TextStyle(color: Colors.blueGrey, fontSize: 13),
                  ),
                ),
            ],
            
            const SizedBox(height: 16),
              if (state.isOnlyPng)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('PNG Optimization', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('• Removes unnecessary metadata\n• Re-encodes efficiently\n• Preserves image quality\n• Preserves PNG format', style: TextStyle(height: 1.5)),
                      SizedBox(height: 8),
                      Text('Size reduction may be limited.', style: TextStyle(fontStyle: FontStyle.italic)),
                    ],
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Quality Presets:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [30, 50, 75, 90].map((preset) {
                        return ChoiceChip(
                          label: Text('$preset%'),
                          selected: state.quality == preset,
                          onSelected: state.isProcessing ? null : (selected) {
                            if (selected) controller.setQuality(preset);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Text('Custom: '),
                        Expanded(
                          child: Slider(
                            value: state.quality.toDouble(),
                            min: 5,
                            max: 100,
                            divisions: 95,
                            label: state.quality.toString(),
                            onChanged: state.isProcessing ? null : (val) {
                              controller.setQuality(val.toInt());
                            },
                          ),
                        ),
                        Text('${state.quality}%'),
                      ],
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
                statusText: state.selectedPaths.length > 1 ? 'Compressing batch (${state.selectedPaths.length} items)...' : 'Compressing image...',
              ),
            ],

            if (state.results.isNotEmpty && !state.isProcessing) ...[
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
                );
              }),
              const SizedBox(height: 16),
            ],

            ElevatedButton(
              onPressed: (state.selectedPaths.isEmpty || state.isProcessing)
                  ? null
                  : () => controller.processImages(),
              child: Text(state.isOnlyPng ? 'Optimize PNG' : 'Compress'),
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
    ));
  }
}
