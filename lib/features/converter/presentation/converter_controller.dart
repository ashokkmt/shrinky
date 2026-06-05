import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/processing_result.dart';
import '../domain/converter_service.dart';

final converterControllerProvider = NotifierProvider<ConverterController, ConverterState>(() {
  return ConverterController();
});

class ConverterState {
  final List<String> selectedPaths;
  final String targetFormat;
  final bool isProcessing;
  final double progress;
  final List<ProcessingResult> results;
  final String? errorMessage;

  ConverterState({
    this.selectedPaths = const [],
    this.targetFormat = 'jpg',
    this.isProcessing = false,
    this.progress = 0.0,
    this.results = const [],
    this.errorMessage,
  });

  bool get isHomogeneous {
    if (selectedPaths.isEmpty) return false;
    final firstExt = path.extension(selectedPaths.first).toLowerCase().replaceAll('.', '');
    final normalizedFirstExt = firstExt == 'jpeg' ? 'jpg' : firstExt;
    return selectedPaths.every((p) {
      final ext = path.extension(p).toLowerCase().replaceAll('.', '');
      return (ext == 'jpeg' ? 'jpg' : ext) == normalizedFirstExt;
    });
  }

  String get sourceFormat {
    if (selectedPaths.isEmpty) return '';
    if (isHomogeneous) {
      final ext = path.extension(selectedPaths.first).toLowerCase().replaceAll('.', '');
      return ext == 'jpeg' ? 'jpg' : ext;
    }
    return 'mixed';
  }

  ConverterState copyWith({
    List<String>? selectedPaths,
    String? targetFormat,
    bool? isProcessing,
    double? progress,
    List<ProcessingResult>? results,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ConverterState(
      selectedPaths: selectedPaths ?? this.selectedPaths,
      targetFormat: targetFormat ?? this.targetFormat,
      isProcessing: isProcessing ?? this.isProcessing,
      progress: progress ?? this.progress,
      results: results ?? this.results,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ConverterController extends Notifier<ConverterState> {
  final ConverterService _service = ConverterService();

  @override
  ConverterState build() {
    return ConverterState();
  }

  void setFiles(List<String> paths) {
    state = state.copyWith(selectedPaths: paths, results: [], clearError: true);
    // If setting files makes the batch homogeneous, and the current target format is the same as the source,
    // we should try to change the target format to a valid one so the UI doesn't look broken.
    if (state.isHomogeneous && state.sourceFormat == state.targetFormat) {
      final availableFormats = ['jpg', 'png', 'webp'].where((f) => f != state.sourceFormat).toList();
      if (availableFormats.isNotEmpty) {
        state = state.copyWith(targetFormat: availableFormats.first);
      }
    }
  }

  void setFormat(String format) {
    state = state.copyWith(targetFormat: format);
  }

  Future<void> processImages() async {
    if (state.selectedPaths.isEmpty) return;
    
    state = state.copyWith(isProcessing: true, progress: 0.0, results: [], clearError: true);
    List<ProcessingResult> currentResults = [];
    
    try {
      for (int i = 0; i < state.selectedPaths.length; i++) {
        final currentPath = state.selectedPaths[i];
        final file = File(currentPath);
        int originalSize = 0;
        if (file.existsSync()) {
          originalSize = await file.length();
        }
        
        final ext = path.extension(currentPath).toLowerCase().replaceAll('.', '');
        final normalizedExt = ext == 'jpeg' ? 'jpg' : ext;

        if (normalizedExt == state.targetFormat) {
          // Skip same-format
          currentResults.add(ProcessingResult(
            success: true,
            skipped: true,
            outputPath: currentPath,
            originalSize: originalSize,
            newSize: originalSize,
          ));
        } else {
          try {
            final outputPath = await _service.convertImage(
              inputPath: currentPath,
              targetFormat: state.targetFormat,
            );
            
            final outputFile = File(outputPath);
            int newSize = 0;
            if (outputFile.existsSync()) {
              newSize = await outputFile.length();
            }

            currentResults.add(ProcessingResult(
              success: true,
              outputPath: outputPath,
              originalSize: originalSize,
              newSize: newSize,
            ));
          } catch (e) {
            currentResults.add(ProcessingResult(
              success: false,
              errorMessage: 'Failed to convert: $e',
              originalSize: originalSize,
            ));
          }
        }
        
        state = state.copyWith(
          progress: (i + 1) / state.selectedPaths.length,
          results: List.from(currentResults),
        );
      }
    } catch (e) {
      state = state.copyWith(errorMessage: 'Batch processing failed: $e');
    } finally {
      state = state.copyWith(isProcessing: false);
    }
  }

  void clear() {
    state = ConverterState();
  }
}
