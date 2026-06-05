import 'dart:io';
import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import '../../../shared/models/processing_result.dart';
import '../domain/resizer_service.dart';

final resizerControllerProvider = NotifierProvider.autoDispose<ResizerController, ResizerState>(() {
  return ResizerController();
});

class ResizerState {
  final List<String> selectedPaths;
  final String? croppedPath;
  final int targetWidth;
  final int targetHeight;
  final bool keepAspectRatio;
  final bool isProcessing;
  final double progress;
  final List<ProcessingResult> results;
  final ProcessingResult? previewResult;
  final bool isPreviewing;
  final String? errorMessage;
  final double? originalAspectRatio;

  ResizerState({
    this.selectedPaths = const [],
    this.croppedPath,
    this.targetWidth = 1080,
    this.targetHeight = 1080,
    this.keepAspectRatio = true,
    this.isProcessing = false,
    this.progress = 0.0,
    this.results = const [],
    this.previewResult,
    this.isPreviewing = false,
    this.errorMessage,
    this.originalAspectRatio,
  });

  ResizerState copyWith({
    List<String>? selectedPaths,
    String? croppedPath,
    int? targetWidth,
    int? targetHeight,
    bool? keepAspectRatio,
    bool? isProcessing,
    double? progress,
    List<ProcessingResult>? results,
    ProcessingResult? previewResult,
    bool? isPreviewing,
    String? errorMessage,
    double? originalAspectRatio,
    bool clearError = false,
    bool clearPreview = false,
  }) {
    return ResizerState(
      selectedPaths: selectedPaths ?? this.selectedPaths,
      croppedPath: clearPreview ? null : (croppedPath ?? this.croppedPath),
      targetWidth: targetWidth ?? this.targetWidth,
      targetHeight: targetHeight ?? this.targetHeight,
      keepAspectRatio: keepAspectRatio ?? this.keepAspectRatio,
      isProcessing: isProcessing ?? this.isProcessing,
      progress: progress ?? this.progress,
      results: results ?? this.results,
      previewResult: clearPreview ? null : (previewResult ?? this.previewResult),
      isPreviewing: isPreviewing ?? this.isPreviewing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      originalAspectRatio: originalAspectRatio ?? this.originalAspectRatio,
    );
  }
}

class ResizerController extends Notifier<ResizerState> {
  final ResizerService _resizerService = ResizerService();

  @override
  ResizerState build() {
    return ResizerState();
  }

  Future<void> setFiles(List<String> paths) async {
    state = state.copyWith(
      selectedPaths: paths,
      results: [],
      clearError: true,
      clearPreview: true,
    );

    if (paths.isNotEmpty) {
      try {
        final bytes = await File(paths.first).readAsBytes();
        final image = img.decodeImage(bytes);
        if (image != null && image.height > 0) {
          final ratio = image.width / image.height;
          state = state.copyWith(
            originalAspectRatio: ratio,
            targetWidth: image.width,
            targetHeight: image.height,
          );
        }
      } catch (e) {
        // Ignore error reading first image dimensions, just proceed with defaults
      }
      _generatePreview();
    }
  }

  void setCroppedPath(String path) async {
    state = state.copyWith(
      croppedPath: path,
      results: [],
      clearError: true,
      clearPreview: true,
    );
    try {
      final bytes = await File(path).readAsBytes();
      final image = img.decodeImage(bytes);
      if (image != null && image.height > 0) {
        state = state.copyWith(originalAspectRatio: image.width / image.height);
      }
    } catch (_) {}
    _generatePreview();
  }

  Timer? _debounceTimer;

  void _schedulePreview() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _generatePreview();
    });
  }

  Future<void> _generatePreview() async {
    if (state.selectedPaths.isEmpty) return;
    if (state.targetWidth <= 0 || state.targetHeight <= 0) return;
    
    final sourcePath = state.croppedPath ?? state.selectedPaths.first;
    state = state.copyWith(isPreviewing: true);

    try {
      final file = File(sourcePath);
      int originalSize = file.existsSync() ? await file.length() : 0;
      final outputPath = await _resizerService.resizeImage(sourcePath, state.targetWidth, state.targetHeight);
      final outputFile = File(outputPath);
      int newSize = outputFile.existsSync() ? await outputFile.length() : 0;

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
        previewResult: ProcessingResult(success: false, errorMessage: e.toString()),
      );
    }
  }

  void setWidth(int width) {
    if (state.keepAspectRatio && state.originalAspectRatio != null) {
      final height = (width / state.originalAspectRatio!).round();
      state = state.copyWith(targetWidth: width, targetHeight: height, clearError: true, clearPreview: true, results: []);
    } else {
      state = state.copyWith(targetWidth: width, clearError: true, clearPreview: true, results: []);
    }
    _schedulePreview();
  }

  void setHeight(int height) {
    if (state.keepAspectRatio && state.originalAspectRatio != null) {
      final width = (height * state.originalAspectRatio!).round();
      state = state.copyWith(targetWidth: width, targetHeight: height, clearError: true, clearPreview: true, results: []);
    } else {
      state = state.copyWith(targetHeight: height, clearError: true, clearPreview: true, results: []);
    }
    _schedulePreview();
  }

  void toggleAspectRatio(bool keep) {
    state = state.copyWith(keepAspectRatio: keep);
    _schedulePreview();
  }

  void setPreset(int width, int height) {
    state = state.copyWith(
      targetWidth: width,
      targetHeight: height,
      keepAspectRatio: false, // Presets override aspect ratio
      clearError: true,
      clearPreview: true,
      results: [],
    );
    _schedulePreview();
  }

  Future<void> processImages() async {
    if (state.selectedPaths.isEmpty) return;

    if (state.targetWidth <= 0 || state.targetHeight <= 0) {
      state = state.copyWith(errorMessage: 'Width and height must be positive numbers');
      return;
    }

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
          final sourcePath = (i == 0 && state.croppedPath != null) ? state.croppedPath! : currentPath;
          String outputPath = await _resizerService.resizeImage(sourcePath, state.targetWidth, state.targetHeight);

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
            errorMessage: 'Failed to resize: $e',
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
    state = ResizerState();
  }
}
