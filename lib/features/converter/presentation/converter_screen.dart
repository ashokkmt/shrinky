import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'converter_controller.dart';
import '../../../shared/widgets/file_picker_widget.dart';
import '../../../shared/utils/file_utils.dart';

class ConverterScreen extends ConsumerWidget {
  const ConverterScreen({super.key});

  List<String> _getAvailableFormats(ConverterState state) {
    const allFormats = ['jpg', 'png', 'webp'];
    if (state.isHomogeneous && state.sourceFormat.isNotEmpty) {
      return allFormats.where((f) => f != state.sourceFormat).toList();
    }
    return allFormats;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(converterControllerProvider);
    final controller = ref.read(converterControllerProvider.notifier);
    
    final availableFormats = _getAvailableFormats(state);
    
    // Ensure the current target format is valid for the UI, or fallback
    String currentTargetFormat = state.targetFormat;
    if (!availableFormats.contains(currentTargetFormat) && availableFormats.isNotEmpty) {
      currentTargetFormat = availableFormats.first;
      // Note: the controller also handles this internally when files are selected, 
      // but this ensures UI consistency if there's a frame lag.
    }

    return Scaffold(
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
              if (!state.isHomogeneous)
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
              Text(state.errorMessage!, style: const TextStyle(color: Colors.red)),
            ],
            const Spacer(),
            if (state.isProcessing) ...[
              LinearProgressIndicator(value: state.progress),
              const SizedBox(height: 8),
              Text('${(state.progress * 100).toStringAsFixed(0)}%'),
            ],
            if (state.results.isNotEmpty && !state.isProcessing) ...[
              Builder(
                builder: (context) {
                  final processedCount = state.results.where((r) => r.success && !r.skipped).length;
                  final skippedCount = state.results.where((r) => r.skipped).length;
                  return Text(
                    'Processed: $processedCount images' + 
                    (skippedCount > 0 ? ' (Skipped: $skippedCount)' : ''),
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
                            .where((r) => r.success && r.outputPath != null && !r.skipped)
                            .map((r) => r.outputPath!)
                            .toList();
                        if (validPaths.isNotEmpty) {
                          await FileUtils.saveFilesToDownloads(validPaths);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Saved ${validPaths.length} images to Gallery')),
                          );
                        } else {
                           ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No new images to save.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.save),
                      label: const Text('Save Converted'),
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
                      label: const Text('Share Converted'),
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
              child: const Text('Convert'),
            ),
          ],
        ),
      ),
    );
  }
}
