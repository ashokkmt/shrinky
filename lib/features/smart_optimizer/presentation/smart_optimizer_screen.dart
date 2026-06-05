import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'smart_optimizer_controller.dart';
import '../../../shared/widgets/file_picker_widget.dart';
import '../../../shared/utils/file_utils.dart';

class SmartOptimizerScreen extends ConsumerWidget {
  const SmartOptimizerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(smartOptimizerControllerProvider);
    final controller = ref.read(smartOptimizerControllerProvider.notifier);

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
      appBar: AppBar(title: const Text('Smart Optimizer')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilePickerWidget(
              allowMultiple: true,
              onFilesSelected: (paths) {
                controller.setFiles(paths);
              },
            ),
            if (hasFiles) ...[
              const SizedBox(height: 16),
              Text(
                'Selected: ${state.selectedPaths.length} images',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
            
            const SizedBox(height: 16),
            const Text('Target Size:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [20, 50, 100, 200, 500, 1024].map((size) {
                return ChoiceChip(
                  label: Text(size == 1024 ? '1 MB' : '$size KB'),
                  selected: state.targetSizeKB == size,
                  onSelected: state.isProcessing ? null : (selected) {
                    if (selected) controller.setTargetSize(size);
                  },
                );
              }).toList(),
            ),

            if (state.isPreviewing)
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.previewResult != null && !state.isProcessing && state.results.isEmpty) ...[
              const SizedBox(height: 16),
              const Text('Preview (First Image):', style: TextStyle(fontWeight: FontWeight.bold)),
              Container(
                margin: const EdgeInsets.only(top: 8, bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blueGrey.withAlpha(25),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Original Format: ${path.extension(state.selectedPaths.first).toUpperCase()}'),
                    Text('Original Size: ${(state.previewResult!.originalSize / 1024).toStringAsFixed(1)} KB'),
                    const Divider(),
                    Text('Final Format: ${state.previewFinalFormat?.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('Final Size: ${(state.previewResult!.newSize / 1024).toStringAsFixed(1)} KB', style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('Method: ${state.previewOptimizationMethod}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                  ],
                ),
              ),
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
              Text(state.errorMessage!, style: const TextStyle(color: Colors.red)),
            ],

            if (state.isProcessing) ...[
              LinearProgressIndicator(value: state.progress),
              const SizedBox(height: 8),
              Text('${(state.progress * 100).toStringAsFixed(0)}%'),
            ],

            if (state.results.isNotEmpty && !state.isProcessing) ...[
              Builder(
                builder: (context) {
                  final processedCount = state.results.where((r) => r.success).length;
                  return Text(
                    'Optimized: $processedCount images',
                    style: const TextStyle(fontWeight: FontWeight.bold),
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

            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: (state.selectedPaths.isEmpty || state.isProcessing)
                  ? null
                  : () => controller.processImages(),
              child: const Text('Optimize to Target Size'),
            ),
          ],
        ),
      ),
    ));
  }
}
