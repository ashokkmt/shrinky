import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/processing_result.dart';
import '../domain/smart_optimizer_service.dart';

final smartOptimizerControllerProvider = NotifierProvider.autoDispose<SmartOptimizerController, SmartOptimizerState>(() {
  return SmartOptimizerController();
});

class SmartOptimizerState {
  final List<String> selectedPaths;
  final String? croppedPath;
  final int targetSizeKB;
  final bool isProcessing;
  final bool isPreviewing;
  final double progress;
  final List<ProcessingResult> results;
  final ProcessingResult? previewResult;
  final String? previewFinalFormat;
  final String? previewOptimizationMethod;
  final String? errorMessage;
  final Map<String, String> finalFormats;
  final Map<String, String> optimizationMethods;

  SmartOptimizerState({
    this.selectedPaths = const [],
    this.croppedPath,
    this.targetSizeKB = 200,
    this.isProcessing = false,
    this.isPreviewing = false,
    this.progress = 0.0,
    this.results = const [],
    this.previewResult,
    this.previewFinalFormat,
    this.previewOptimizationMethod,
    this.errorMessage,
    this.finalFormats = const {},
    this.optimizationMethods = const {},
  });

  SmartOptimizerState copyWith({
    List<String>? selectedPaths,
    String? croppedPath,
    int? targetSizeKB,
    bool? isProcessing,
    bool? isPreviewing,
    double? progress,
    List<ProcessingResult>? results,
    ProcessingResult? previewResult,
    String? previewFinalFormat,
    String? previewOptimizationMethod,
    String? errorMessage,
    Map<String, String>? finalFormats,
    Map<String, String>? optimizationMethods,
    bool clearError = false,
    bool clearPreview = false,
  }) {
    return SmartOptimizerState(
      selectedPaths: selectedPaths ?? this.selectedPaths,
      croppedPath: clearPreview ? null : (croppedPath ?? this.croppedPath),
      targetSizeKB: targetSizeKB ?? this.targetSizeKB,
      isProcessing: isProcessing ?? this.isProcessing,
      isPreviewing: isPreviewing ?? this.isPreviewing,
      progress: progress ?? this.progress,
      results: results ?? this.results,
      previewResult: clearPreview ? null : (previewResult ?? this.previewResult),
      previewFinalFormat: clearPreview ? null : (previewFinalFormat ?? this.previewFinalFormat),
      previewOptimizationMethod: clearPreview ? null : (previewOptimizationMethod ?? this.previewOptimizationMethod),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      finalFormats: finalFormats ?? this.finalFormats,
      optimizationMethods: optimizationMethods ?? this.optimizationMethods,
    );
  }
}

class SmartOptimizerController extends Notifier<SmartOptimizerState> {
  final SmartOptimizerService _optimizerService = SmartOptimizerService();
  Timer? _debounceTimer;

  @override
  SmartOptimizerState build() {
    return SmartOptimizerState();
  }

  void setFiles(List<String> paths) {
    state = state.copyWith(
      selectedPaths: paths,
      results: [],
      clearError: true,
      clearPreview: true,
      finalFormats: {},
      optimizationMethods: {},
    );
    _generatePreview();
  }

  void setTargetSize(int sizeKB) {
    state = state.copyWith(
      targetSizeKB: sizeKB, 
      results: [],
      clearError: true,
      clearPreview: true, // Stale result policy: clear preview on parameter change
    );
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _generatePreview();
    });
  }

  void setCroppedPath(String path) {
    state = state.copyWith(
      croppedPath: path,
      results: [],
      clearError: true,
      clearPreview: true, // Stale result policy: clear preview on crop
    );
    _generatePreview();
  }

  Future<void> _generatePreview() async {
    if (state.selectedPaths.isEmpty) return;
    
    final sourcePath = state.croppedPath ?? state.selectedPaths.first;
    state = state.copyWith(isPreviewing: true);

    try {
      final file = File(sourcePath);
      int originalSize = 0;
      if (file.existsSync()) {
        originalSize = await file.length();
      }

      final result = await _optimizerService.optimizeToTargetSize(sourcePath, state.targetSizeKB);

      int newSize = 0;
      final outputFile = File(result.outputPath);
      if (outputFile.existsSync()) {
        newSize = await outputFile.length();
      }

      state = state.copyWith(
        isPreviewing: false,
        previewResult: ProcessingResult(
          success: true,
          outputPath: result.outputPath,
          originalSize: originalSize,
          newSize: newSize,
        ),
        previewFinalFormat: result.finalFormat,
        previewOptimizationMethod: result.optimizationMethod,
      );
    } catch (e) {
      state = state.copyWith(
        isPreviewing: false,
        previewResult: ProcessingResult(
          success: false,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  Future<void> processImages() async {
    if (state.selectedPaths.isEmpty) return;

    state = state.copyWith(isProcessing: true, progress: 0.0, results: [], clearError: true);
    List<ProcessingResult> currentResults = [];
    Map<String, String> currentFormats = Map.from(state.finalFormats);
    Map<String, String> currentMethods = Map.from(state.optimizationMethods);

    try {
      for (int i = 0; i < state.selectedPaths.length; i++) {
        final currentPath = state.selectedPaths[i];
        final file = File(currentPath);
        int originalSize = 0;
        if (file.existsSync()) {
          originalSize = await file.length();
        }

        try {
          final sourcePath = state.croppedPath ?? currentPath;
          final result = await _optimizerService.optimizeToTargetSize(sourcePath, state.targetSizeKB);

          int newSize = 0;
          final outputFile = File(result.outputPath);
          if (outputFile.existsSync()) {
            newSize = await outputFile.length();
          }

          currentResults.add(ProcessingResult(
            success: true,
            outputPath: result.outputPath,
            originalSize: originalSize,
            newSize: newSize,
          ));
          currentFormats[result.outputPath] = result.finalFormat;
          currentMethods[result.outputPath] = result.optimizationMethod;

        } catch (e) {
          currentResults.add(ProcessingResult(
            success: false,
            errorMessage: 'Failed to optimize: $e',
            originalSize: originalSize,
          ));
        }

        state = state.copyWith(
          progress: (i + 1) / state.selectedPaths.length,
          results: List.from(currentResults),
          finalFormats: currentFormats,
          optimizationMethods: currentMethods,
        );
      }
    } catch (e) {
      state = state.copyWith(errorMessage: 'Batch processing failed: $e');
    } finally {
      state = state.copyWith(isProcessing: false);
    }
  }

  void clear() {
    _debounceTimer?.cancel();
    state = SmartOptimizerState();
  }
}
