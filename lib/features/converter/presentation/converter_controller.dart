import 'dart:io';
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
        final path = state.selectedPaths[i];
        final file = File(path);
        int originalSize = 0;
        if (file.existsSync()) {
          originalSize = await file.length();
        }
        
        try {
          final outputPath = await _service.convertImage(
            inputPath: path,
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
