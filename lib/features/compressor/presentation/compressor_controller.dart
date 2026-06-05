import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/models/processing_result.dart';
import '../domain/compressor_service.dart';


final compressorControllerProvider = NotifierProvider.autoDispose<CompressorController, CompressorState>(() {
  return CompressorController();
});

class CompressorState {
  final List<String> selectedPaths;
  final int quality;
  final bool isProcessing;
  final bool isPreviewing;
  final double progress;
  final List<ProcessingResult> results;
  final ProcessingResult? previewResult;
  final String? errorMessage;

  CompressorState({
    this.selectedPaths = const [],
    this.quality = 80,
    this.isProcessing = false,
    this.isPreviewing = false,
    this.progress = 0.0,
    this.results = const [],
    this.previewResult,
    this.errorMessage,
  });

  bool get hasPng {
    return selectedPaths.any((p) => p.toLowerCase().endsWith('.png'));
  }

  bool get isOnlyPng {
    if (selectedPaths.isEmpty) return false;
    return selectedPaths.every((p) => p.toLowerCase().endsWith('.png'));
  }

  CompressorState copyWith({
    List<String>? selectedPaths,
    int? quality,
    bool? isProcessing,
    bool? isPreviewing,
    double? progress,
    List<ProcessingResult>? results,
    ProcessingResult? previewResult,
    String? errorMessage,
    bool clearError = false,
    bool clearPreview = false,
  }) {
    return CompressorState(
      selectedPaths: selectedPaths ?? this.selectedPaths,
      quality: quality ?? this.quality,
      isProcessing: isProcessing ?? this.isProcessing,
      isPreviewing: isPreviewing ?? this.isPreviewing,
      progress: progress ?? this.progress,
      results: results ?? this.results,
      previewResult: clearPreview ? null : (previewResult ?? this.previewResult),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CompressorController extends Notifier<CompressorState> {
  final CompressorService _qualityService = CompressorService();
  Timer? _debounceTimer;

  @override
  CompressorState build() {
    return CompressorState();
  }

  void setFiles(List<String> paths) {
    state = state.copyWith(
      selectedPaths: paths,
      results: [],
      clearError: true,
      clearPreview: true,
    );
    _generatePreview();
  }

  void setQuality(int quality) {
    state = state.copyWith(
      quality: quality, 
      results: [],
      clearError: true,
      clearPreview: true, // Stale result policy
    );
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _generatePreview();
    });
  }

  Future<void> _generatePreview() async {
    if (state.selectedPaths.isEmpty) return;
    
    // We only preview the first image for simplicity
    final firstPath = state.selectedPaths.first;
    state = state.copyWith(isPreviewing: true);

    try {
      final file = File(firstPath);
      int originalSize = 0;
      if (file.existsSync()) {
        originalSize = await file.length();
      }

      String outputPath;
      if (firstPath.toLowerCase().endsWith('.png')) {
        outputPath = await _qualityService.optimizePng(firstPath);
      } else {
        outputPath = await _qualityService.compressWithQuality(firstPath, state.quality);
      }

      int newSize = 0;
      final outputFile = File(outputPath);
      if (outputFile.existsSync()) {
        newSize = await outputFile.length();
      }

      state = state.copyWith(
        isPreviewing: false,
        previewResult: ProcessingResult(
          success: true,
          outputPath: outputPath,
          originalSize: originalSize,
          newSize: newSize,
        ),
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

    try {
      for (int i = 0; i < state.selectedPaths.length; i++) {
        final currentPath = state.selectedPaths[i];
        final file = File(currentPath);
        int originalSize = 0;
        if (file.existsSync()) {
          originalSize = await file.length();
        }

        try {
          String outputPath;
          if (currentPath.toLowerCase().endsWith('.png')) {
            outputPath = await _qualityService.optimizePng(currentPath);
          } else {
            outputPath = await _qualityService.compressWithQuality(currentPath, state.quality);
          }

          int newSize = 0;
          final outputFile = File(outputPath);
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
            errorMessage: 'Failed to compress: $e',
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
    _debounceTimer?.cancel();
    state = CompressorState();
  }
}
