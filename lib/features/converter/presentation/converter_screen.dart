import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'converter_controller.dart';
import '../../../shared/widgets/file_picker_widget.dart';
import '../../../shared/utils/file_utils.dart';
import '../../../shared/widgets/comparison_card.dart';
import '../../../shared/models/processing_result.dart';
import '../../../shared/widgets/error_message_widget.dart';
import '../../../shared/widgets/processing_progress_widget.dart';
class ConverterScreen extends ConsumerWidget {
  const ConverterScreen({super.key});

  List<String> _getAvailableFormats(ConverterState state) {
    return const ['jpg', 'png'];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(converterControllerProvider);
    final controller = ref.read(converterControllerProvider.notifier);
    
    final availableFormats = _getAvailableFormats(state);
    final isSameFormat = state.isHomogeneous && state.sourceFormat == state.targetFormat;
    
    // The dropdown should always show the target format. 
    // If it's the same format, we still show it, but the 'Convert' button is disabled and a warning is shown.
    String? currentTargetFormat = state.targetFormat;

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
      appBar: AppBar(title: const Text('Converter')),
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
                const SizedBox(width: 16),
                DropdownButton<String>(
                  value: currentTargetFormat,
                  items: availableFormats.map((fmt) {
                    return DropdownMenuItem(
                      value: fmt,
                      child: Text(fmt.toUpperCase()),
                    );
                  }).toList(),
                  onChanged: state.isProcessing ? null : (val) {
                    if (val != null) controller.setFormat(val);
                  },
                ),
              ],
            ),
            if (state.selectedPaths.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Selected: ${state.selectedPaths.length} images (Source: ${state.sourceFormat.toUpperCase()})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              if (isSameFormat)
                const Padding(
                  padding: EdgeInsets.only(top: 8.0),
                  child: Text(
                    'Source and target formats are the same. Use Compressor to reduce file size.',
                    style: TextStyle(color: Colors.red, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                )
              else if (!state.isHomogeneous)
                const Padding(
                  padding: EdgeInsets.only(top: 8.0),
                  child: Text(
                    'Warning: Images already matching the target format will be skipped.',
                    style: TextStyle(color: Colors.orange, fontSize: 13),
                  ),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text(
                  'Tip: To reduce file size without changing format, use the Compressor feature.',
                  style: TextStyle(color: Colors.blueGrey, fontSize: 13),
                ),
              ),
            ],
            if (state.errorMessage != null) ...[
              const SizedBox(height: 16),
              ErrorMessageWidget(errorMessage: state.errorMessage!),
            ],
            const Spacer(),
            if (state.isProcessing) ...[
              ProcessingProgressWidget(
                completedProgress: state.progress,
                totalItems: state.selectedPaths.length,
                statusText: state.selectedPaths.length > 1 ? 'Converting batch (${state.selectedPaths.length} items)...' : 'Converting image...',
              ),
            ],
            if (state.results.isNotEmpty && !state.isProcessing) ...[
              Builder(
                builder: (context) {
                  final processedCount = state.results.where((r) => r.success && !r.skipped).length;
                  final skippedCount = state.results.where((r) => r.skipped).length;
                  final firstSuccess = state.results.cast<ProcessingResult?>().firstWhere(
                        (r) => r != null && r.success && !r.skipped,
                        orElse: () => null,
                      );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (firstSuccess != null) ...[
                        ComparisonCard(
                          originalSize: firstSuccess.originalSize,
                          newSize: firstSuccess.newSize,
                          originalFormat: state.sourceFormat,
                          newFormat: state.targetFormat,
                        ),
                        const SizedBox(height: 16),
                      ],
                      Text(
                        'Processed: $processedCount images${skippedCount > 0 ? ' (Skipped: $skippedCount)' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
            ],

            ElevatedButton(
              onPressed: (state.selectedPaths.isEmpty || state.isProcessing || isSameFormat)
                  ? null
                  : () => controller.processImages(),
              child: const Text('Convert'),
            ),

            if (state.results.isNotEmpty && !state.isProcessing) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final validPaths = state.results
                            .where((r) => r.success && r.outputPath != null && !r.skipped)
                            .map((r) => r.outputPath!)
                            .toList();
                        if (validPaths.isNotEmpty) {
                          await FileUtils.saveFilesToDownloads(validPaths);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Saved ${validPaths.length} images to Gallery')),
                            );
                          }
                        } else {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('No new images to save.')),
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
                            .where((r) => r.success && r.outputPath != null && !r.skipped)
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
