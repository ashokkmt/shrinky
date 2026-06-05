import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'converter_controller.dart';
import '../../../shared/widgets/file_picker_widget.dart';
import '../../../shared/utils/file_utils.dart';

class ConverterScreen extends ConsumerWidget {
  const ConverterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(converterControllerProvider);
    final controller = ref.read(converterControllerProvider.notifier);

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
                  value: state.targetFormat,
                  items: const [
                    DropdownMenuItem(value: 'jpg', child: Text('JPG')),
                    DropdownMenuItem(value: 'png', child: Text('PNG')),
                    DropdownMenuItem(value: 'webp', child: Text('WEBP')),
                  ],
                  onChanged: state.isProcessing ? null : (val) {
                    if (val != null) controller.setFormat(val);
                  },
                ),
              ],
            ),
            if (state.selectedPaths.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Selected: ${state.selectedPaths.length} images'),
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
              Text('Processed: ${state.results.length} images'),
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
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Saved to Gallery')),
                          );
                        }
                      },
                      icon: const Icon(Icons.save),
                      label: const Text('Save All'),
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
                      label: const Text('Share All'),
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
