import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shrinky/src/rust/api/editor.dart';
import 'dart:typed_data';
import 'editor_state_models.dart';
import 'optimization_cache.dart';
import 'performance_provider.dart';
import 'editor_telemetry.dart';

// ---------------------------------------------------------------------------
// Global optimization cache — shared across the entire editor lifecycle.
// Stores encoded image results keyed by content hash.
// ---------------------------------------------------------------------------
final optimizationCache = OptimizationCache(
  maxMemoryBytes: 100 * 1024 * 1024, // 100 MB budget (stores both preview + export)
  maxEntries: 20,
);

// ---------------------------------------------------------------------------
// Editor State
// ---------------------------------------------------------------------------

class EditorState {
  final String? originalFilePath;
  final EditorEngine? engine;

  final int? originalSizeBytes;
  final int? originalWidth;
  final int? originalHeight;

  final bool showOriginal;
  final EditorTool activeTool;
  final bool isCropping;

  final List<SessionSnapshot> history;
  final int historyIndex;
  
  // The active, uncommitted UI state
  final SessionSnapshot? workingSnapshot;

  final bool isLoading;
  final bool isOptimizing;
  final bool isExportingBackground;
  final String? error;
  final ExportMetadata? currentExportMetadata;

  EditorState({
    this.originalFilePath,
    this.engine,
    this.originalSizeBytes,
    this.originalWidth,
    this.originalHeight,
    this.showOriginal = false,
    this.activeTool = EditorTool.compress,
    this.isCropping = false,
    this.history = const [],
    this.historyIndex = 0,
    this.workingSnapshot,
    this.isLoading = false,
    this.isOptimizing = false,
    this.isExportingBackground = false,
    this.error,
    this.currentExportMetadata,
  });

  bool get canUndo => historyIndex > 0;
  bool get canRedo => historyIndex < history.length - 1;

  // ---- Derived getters: resolve data from global cache ----

  /// Preview image bytes from cache.
  Uint8List? get previewBytes {
    final hash = workingSnapshot?.optimizationHash;
    if (hash == null) return null;
    return optimizationCache.get(hash)?.previewBytes;
  }

  /// The original unmodified proxy bytes (from the first snapshot).
  Uint8List? get originalPreviewBytes {
    if (history.isEmpty) return null;
    final hash = history.first.optimizationHash;
    if (hash == null) return null;
    return optimizationCache.get(hash)?.previewBytes;
  }

  /// Optimized file size in KB (from full-res export).
  int? get optimizedSizeKb {
    final hash = workingSnapshot?.fullResHash;
    if (hash == null) return null;
    return optimizationCache.get(hash)?.sizeKb;
  }

  /// Preview file size in KB (approximate, for debugging).
  int? get previewSizeKb {
    final hash = workingSnapshot?.optimizationHash;
    if (hash == null) return null;
    return optimizationCache.get(hash)?.sizeKb;
  }

  /// Export file path on disk (from full-res export).
  String? get exportFilePath {
    final hash = workingSnapshot?.fullResHash;
    if (hash == null) return null;
    return optimizationCache.get(hash)?.exportFilePath;
  }

  EditorState copyWith({
    String? originalFilePath,
    EditorEngine? engine,
    int? originalSizeBytes,
    int? originalWidth,
    int? originalHeight,
    bool? showOriginal,
    EditorTool? activeTool,
    bool? isCropping,
    List<SessionSnapshot>? history,
    int? historyIndex,
    SessionSnapshot? workingSnapshot,
    bool? isLoading,
    bool? isOptimizing,
    bool? isExportingBackground,
    String? error,
    ExportMetadata? currentExportMetadata,
    bool clearExportMetadata = false,
  }) {
    return EditorState(
      originalFilePath: originalFilePath ?? this.originalFilePath,
      engine: engine ?? this.engine,
      originalSizeBytes: originalSizeBytes ?? this.originalSizeBytes,
      originalWidth: originalWidth ?? this.originalWidth,
      originalHeight: originalHeight ?? this.originalHeight,
      showOriginal: showOriginal ?? this.showOriginal,
      activeTool: activeTool ?? this.activeTool,
      isCropping: isCropping ?? this.isCropping,
      history: history ?? this.history,
      historyIndex: historyIndex ?? this.historyIndex,
      workingSnapshot: workingSnapshot ?? this.workingSnapshot,
      isLoading: isLoading ?? this.isLoading,
      isOptimizing: isOptimizing ?? this.isOptimizing,
      isExportingBackground: isExportingBackground ?? this.isExportingBackground,
      error: error ?? this.error,
      currentExportMetadata: clearExportMetadata ? null : (currentExportMetadata ?? this.currentExportMetadata),
    );
  }
}

// ---------------------------------------------------------------------------
// Editor Notifier
// ---------------------------------------------------------------------------

/// Maximum number of undo/redo history entries.
const int _maxHistoryEntries = 20;

/// Maximum preview resolution (longest side in pixels).
const int _maxPreviewDimension = 1440;



/// Shorthand for the dev logger singleton.
EditorTelemetry get _log => EditorTelemetry.instance;

class EditorNotifier extends Notifier<EditorState> {
  // ---- Optimization lock: prevents duplicate concurrent optimizations ----
  String? _activeOptimizationHash;
  Completer<void>? _activeOptimizationCompleter;

  // ---- Background export tracking ----
  Future<void>? _backgroundExportFuture;
  String? _backgroundExportHash;
  Timer? _exportDebounceTimer;
  int _activeExportJobs = 0;

  @override
  EditorState build() {
    return EditorState();
  }

  // ---- UI State Updaters (Update workingSnapshot, NO optimization) ----
  
  void updateCompressState(CompressState compressState) {
    if (state.workingSnapshot == null) return;
    state = state.copyWith(
      workingSnapshot: state.workingSnapshot!.copyWith(compressState: compressState),
    );
  }

  void updateResizeState(ResizeState resizeState) {
    if (state.workingSnapshot == null) return;
    state = state.copyWith(
      workingSnapshot: state.workingSnapshot!.copyWith(resizeState: resizeState),
    );
  }

  void updateEditState(EditSessionState editState) {
    if (state.workingSnapshot == null) return;
    state = state.copyWith(
      workingSnapshot: state.workingSnapshot!.copyWith(editState: editState),
    );
  }

  // ---- Meaningful Image Updaters (DO trigger optimization & push snapshot) ----

  Future<void> submitExportSettings(CompressState newCompressState, {String reason = "Settings Changed"}) async {
    if (state.engine == null || state.workingSnapshot == null) return;
    final snapshot = state.workingSnapshot!.copyWith(compressState: newCompressState);
    await _commitSnapshot(snapshot, reason);
  }

  Future<void> addOperations(List<EditOperation> ops, {ResizeState? newResizeState, EditSessionState? newEditState, String reason = "Operations Added"}) async {
    if (state.engine == null || state.workingSnapshot == null || ops.isEmpty) return;
    final currentOps = List<EditOperation>.from(state.workingSnapshot!.operations)..addAll(ops);
    
    var snapshot = state.workingSnapshot!.copyWith(operations: currentOps);
    if (newResizeState != null) snapshot = snapshot.copyWith(resizeState: newResizeState);
    if (newEditState != null) snapshot = snapshot.copyWith(editState: newEditState);

    await _commitSnapshot(snapshot, reason);
  }

  // ---- Core Commit Pipeline ----
  //
  // Architecture:
  //   1. Check cache for preview hit
  //   2. If miss: apply ops WITH preview scale in a SINGLE applyOperations call → encode → show preview
  //   3. After preview is shown: kick off background full-res export generation
  //   4. Save/Share checks for full-res cache hit first; if miss, generates synchronously
  //

  Future<void> _commitSnapshot(SessionSnapshot snapshot, String reason) async {
    final previewHash = _generatePreviewHash(snapshot);
    final fullResHash = _generateHash(snapshot);

    // ============================================================
    // CHECK 1: Skip optimization if target size mode has no target
    // ============================================================
    if (snapshot.compressState.exportMode == ExportMode.targetSize && 
        snapshot.compressState.targetSizeSettings.targetSizeKb == null) {
       
       final oldOpsHash = _generateOpsHash(state.workingSnapshot?.operations ?? []);
       final newOpsHash = _generateOpsHash(snapshot.operations);
       
       if (oldOpsHash == newOpsHash && state.workingSnapshot?.optimizationHash != null) {
          final preservedSnapshot = snapshot.copyWith(
             optimizationHash: state.workingSnapshot!.optimizationHash,
             fullResHash: fullResHash,
          );
          _pushHistory(preservedSnapshot, reason);
          ref.read(performanceProvider.notifier).recordCacheHit(reason: "No Target Size: $reason");
          final bytesSaved = state.workingSnapshot?.optimizationHash != null 
              ? (optimizationCache.get(state.workingSnapshot!.optimizationHash!)?.previewBytes.length ?? 0)
              : 0;
          _log.logCacheProfile(
            previewCacheHit: true,
            exportCacheHit: false,
            cacheKey: previewHash,
            cacheMemoryMb: optimizationCache.memoryUsageMb,
            bytesSaved: bytesSaved,
          );
          _scheduleBackgroundExport(preservedSnapshot, reason);
          return;
       }
    }

    // ============================================================
    // CHECK 2: Global cache lookup
    // ============================================================
    final cached = optimizationCache.get(previewHash);
    if (cached != null) {
      final cachedSnapshot = snapshot.copyWith(
        optimizationHash: previewHash,
        fullResHash: fullResHash,
      );
      _pushHistory(cachedSnapshot, reason);
      ref.read(performanceProvider.notifier).recordCacheHit(reason: "Global Cache Hit: $reason");
      _log.logCacheProfile(
        previewCacheHit: true,
        exportCacheHit: false,
        cacheKey: previewHash,
        cacheMemoryMb: optimizationCache.memoryUsageMb,
        bytesSaved: cached.previewBytes.length,
      );
      _scheduleBackgroundExport(cachedSnapshot, reason);
      return;
    }

    // ============================================================
    // CHECK 3: Optimization lock — prevent duplicate concurrent runs
    // ============================================================
    if (_activeOptimizationHash == previewHash && _activeOptimizationCompleter != null) {
      _log.log('optimization_deduplicated', {'hash': previewHash, 'reason': reason});
      try {
        await _activeOptimizationCompleter!.future;
      } catch (_) {}
      final afterWait = optimizationCache.get(previewHash);
      if (afterWait != null) {
        final s = snapshot.copyWith(
          optimizationHash: previewHash,
          fullResHash: fullResHash,
        );
        _pushHistory(s, reason);
        ref.read(performanceProvider.notifier).recordCacheHit(reason: "Dedup Cache Hit: $reason");
        _scheduleBackgroundExport(s, reason);
        return;
      }
    }

    // ============================================================
    // CACHE MISS — generate preview at scaled resolution
    // ============================================================
    _log.logCacheProfile(
      previewCacheHit: false,
      exportCacheHit: false,
      cacheKey: previewHash,
      cacheMemoryMb: optimizationCache.memoryUsageMb,
    );
    state = state.copyWith(isOptimizing: true, error: null);

    _activeOptimizationHash = previewHash;
    _activeOptimizationCompleter = Completer<void>();
    
    try {
      final stopwatch = Stopwatch()..start();
      
      // Determine if preview scaling is needed
      // We need the current engine dimensions BEFORE applying ops.
      // Since applyOperations resets to original + replays, we need to
      // figure out the post-ops dimensions.
      //
      // Strategy: Apply ops once to get dimensions, then decide on scaling.
      // But to avoid double-apply, we build the ops list with scale appended
      // and do a SINGLE applyOperations call.

      // Calculate resulting dimensions mathematically without processing pixels
      final ffiStart1 = Stopwatch()..start();
      final dims = EditorEngine.calculateDimensions(
        originalWidth: state.originalWidth ?? 0, 
        originalHeight: state.originalHeight ?? 0, 
        operations: snapshot.operations,
      );
      final ffiDimTime = ffiStart1.elapsedMilliseconds;
      _log.log('profiling_ffi_apply_dims', {'time_ms': ffiDimTime});
      final postOpsW = dims.$1;
      final postOpsH = dims.$2;

      final ffiStart2 = Stopwatch()..start();
      ApplyMetrics applyMetrics = await state.engine!.applyOperations(operations: snapshot.operations, isExport: false);
      int ffiCallMs2 = ffiStart2.elapsedMilliseconds;
      _log.logFfiProfile(ffiCallMs: ffiCallMs2, ffiReturnMs: 0, bytesSentToRust: 0, bytesReceivedFromRust: 0);
      
      _log.logWorkProfile(
        imageDimensions: '${postOpsW}x$postOpsH',
        previewDimensions: 'proxy', // Real dimensions are reported by Rust metrics
        sourceUsed: 'PROXY',
      );

      final ffiOptStart = Stopwatch()..start();
      final result = await _runOptimization(snapshot, isPreview: true);
      final ffiOptTime = ffiOptStart.elapsedMilliseconds;
      _log.logFfiProfile(ffiCallMs: ffiOptTime, ffiReturnMs: 0, bytesSentToRust: 0, bytesReceivedFromRust: result?.bytes.length ?? 0);
      stopwatch.stop();

      final uiStart = Stopwatch()..start();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _log.logUiProfile(uiRebuildMs: uiStart.elapsedMilliseconds);
      });

      _log.logDetailedPreviewPipeline(
        applyEditsMs: applyMetrics.applyEditsMs.toInt(),
        applyCropMs: applyMetrics.cropMs.toInt(),
        applyRotateMs: applyMetrics.rotateMs.toInt(),
        applyFlipMs: applyMetrics.flipMs.toInt(),
        applyStraightenMs: applyMetrics.straightenMs.toInt(),
        applyResizeMs: applyMetrics.resizeMs.toInt(),
        cloneOriginalMs: applyMetrics.cloneOriginalMs.toInt(),
        previewScaleMs: ffiCallMs2 - applyMetrics.applyEditsMs.toInt(),
        previewEncodeMs: result?.encodeTimeMs.toInt() ?? 0,
        previewTransferMs: ffiOptTime - (result?.encodeTimeMs.toInt() ?? 0),
        previewDecodeMs: 0,
        uiRefreshMs: 0,
        totalPreviewMs: stopwatch.elapsedMilliseconds,
        sourceUsed: 'FULL_RES',
        sourceDimensions: '${state.originalWidth}x${state.originalHeight}',
        codecUsed: result?.codecUsed,
        qualityUsed: result?.qualityUsed,
        outputDimensions: result != null ? '${result.width}x${result.height}' : null,
        outputSizeKb: result != null ? (result.sizeBytes.toInt() / 1000).round() : null,
        pixelsProcessed: (state.originalWidth ?? 0) * (state.originalHeight ?? 0),
        resizeFilterType: applyMetrics.resizeFilterType,
      );

      if (result != null) {
        final codec = _getActiveCodec(snapshot);
        final ext = _codecToExtension(codec);

        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/preview_${DateTime.now().millisecondsSinceEpoch}.$ext');
        final ioStart = Stopwatch()..start();
        await file.writeAsBytes(result.bytes);
        final ioTime = ioStart.elapsedMilliseconds;
        _log.log('profiling_io_write_preview', {'time_ms': ioTime});

        final resultSizeKb = (result.bytes.length / 1000).round();

        optimizationCache.put(previewHash, CachedResult(
          previewBytes: Uint8List.fromList(result.bytes),
          sizeKb: resultSizeKb,
          exportFilePath: file.path,
        ));

        final processedSnapshot = snapshot.copyWith(
          optimizationHash: previewHash,
          fullResHash: fullResHash,
        );
        _pushHistory(processedSnapshot, reason);

        ref.read(performanceProvider.notifier).recordOptimization(
          timeMs: stopwatch.elapsedMilliseconds, 
          reason: reason,
          cacheEntries: optimizationCache.entryCount,
          cacheMemoryMb: optimizationCache.memoryUsageMb,
        );



        // ============================================================
        // BACKGROUND: Generate full-res export so Save/Share is instant
        // ============================================================
        _scheduleBackgroundExport(snapshot, reason, previewResult: result);
      }

      _activeOptimizationCompleter?.complete();
    } catch (e) {
      _activeOptimizationCompleter?.completeError(e);
      state = state.copyWith(isOptimizing: false, error: e.toString());
      _log.logError(context: 'commitSnapshot', error: e.toString());
      return;
    } finally {
      _activeOptimizationHash = null;
      _activeOptimizationCompleter = null;
    }

    state = state.copyWith(isOptimizing: false);
  }

  /// Kick off full-resolution export generation in the background.
  /// This runs AFTER the preview is shown, so the user sees instant feedback
  /// while the export is being prepared.
  void _scheduleBackgroundExport(SessionSnapshot snapshot, String reason, {ProcessedImage? previewResult}) {
    final fullResHash = _generateHash(snapshot);
    
    // Skip if full-res is already cached
    final cachedResult = optimizationCache.get(fullResHash);
    if (cachedResult != null) {
      _log.log('bg_export_skipped', {'hash': fullResHash, 'reason': 'already cached'});
      state = state.copyWith(
        isExportingBackground: false,
        currentExportMetadata: cachedResult.metadata,
      );
      return;
    }

    // Cancel existing timer
    if (_exportDebounceTimer?.isActive ?? false) {
      if (_backgroundExportHash != null) {
        _log.logExportQueueUpdate(action: 'cancelled', depth: _activeExportJobs, hash: _backgroundExportHash);
      }
      _exportDebounceTimer!.cancel();
    }

    // Set UI to estimating
    state = state.copyWith(isExportingBackground: true);

    _backgroundExportHash = fullResHash;
    final queueTime = DateTime.now();
    _log.logExportQueueUpdate(action: 'queued', depth: _activeExportJobs + 1, hash: fullResHash);

    _exportDebounceTimer = Timer(const Duration(milliseconds: 500), () async {
      final oldFuture = _backgroundExportFuture;
      if (oldFuture != null) {
        try { await oldFuture; } catch (_) {}
      }

      if (_backgroundExportHash != fullResHash) {
        _log.logExportQueueUpdate(action: 'cancelled', depth: _activeExportJobs, hash: fullResHash);
        return;
      }
      
      _backgroundExportFuture = _generateFullResExport(snapshot, fullResHash, reason, queueTime, previewResult: previewResult);
    });
  }

  Future<void> _generateFullResExport(SessionSnapshot snapshot, String fullResHash, String reason, DateTime queueTime, {ProcessedImage? previewResult}) async {
    _activeExportJobs++;
    final queueWaitMs = DateTime.now().difference(queueTime).inMilliseconds;
    try {
      final stopwatch = Stopwatch()..start();
      _log.logBgExportStarted(hash: fullResHash, reason: reason, activeExportJobs: _activeExportJobs);

      // Apply operations at full resolution
      final ffiFullStart = Stopwatch()..start();
      final applyMetrics = await state.engine!.applyOperations(operations: snapshot.operations, isExport: true);
      final ffiFullTime = ffiFullStart.elapsedMilliseconds;
      _log.logFfiProfile(ffiCallMs: ffiFullTime, ffiReturnMs: 0, bytesSentToRust: 0, bytesReceivedFromRust: 0);

      // Encode at full resolution
      final ffiEncStart = Stopwatch()..start();
      final result = await _runOptimization(snapshot, isPreview: false);
      final ffiEncTime = ffiEncStart.elapsedMilliseconds;
      _log.logFfiProfile(ffiCallMs: ffiEncTime, ffiReturnMs: 0, bytesSentToRust: 0, bytesReceivedFromRust: result?.bytes.length ?? 0);

      if (result?.targetSizeMetrics != null) {
        for (final iter in result!.targetSizeMetrics!.iterations) {
          _log.logTargetSizeIteration(
            iterationNumber: iter.iterationNumber,
            qualityUsed: iter.qualityUsed,
            encodedSizeKb: iter.encodedSizeKb,
            iterationTimeMs: iter.iterationTimeMs.toInt(),
            distanceFromTarget: iter.distanceFromTargetKb,
            isBestCandidateUpdate: iter.isBestCandidateUpdate,
          );
        }
        _log.logTargetSizeSummary(
          targetSizeTotalMs: result.targetSizeMetrics!.targetSizeTotalMs.toInt(),
          targetIterations: result.targetSizeMetrics!.targetIterations,
          finalSelectedSizeKb: result.targetSizeMetrics!.finalSelectedSizeKb,
          finalSelectedQuality: result.targetSizeMetrics!.finalSelectedQuality,
        );
      }

      final ioStart = Stopwatch()..start();
      String? filePath;
      if (result != null) {
        final codec = _getActiveCodec(snapshot);
        final ext = _codecToExtension(codec);
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/export_${DateTime.now().millisecondsSinceEpoch}.$ext');
        await file.writeAsBytes(result.bytes);
        filePath = file.path;
      }
      final ioTime = ioStart.elapsedMilliseconds;

      _log.logDetailedExportPipeline(
        applyFullMs: applyMetrics.applyEditsMs.toInt(),
        applyCropMs: applyMetrics.cropMs.toInt(),
        applyRotateMs: applyMetrics.rotateMs.toInt(),
        applyFlipMs: applyMetrics.flipMs.toInt(),
        applyStraightenMs: applyMetrics.straightenMs.toInt(),
        applyResizeMs: applyMetrics.resizeMs.toInt(),
        cloneOriginalMs: applyMetrics.cloneOriginalMs.toInt(),
        encodeFullMs: result?.encodeTimeMs.toInt() ?? 0,
        fileWriteMs: ioTime,
        queueWaitMs: queueWaitMs,
        processingMs: stopwatch.elapsedMilliseconds,
        totalExportMs: queueWaitMs + stopwatch.elapsedMilliseconds,
        sourceUsed: 'FULL_RES',
        sourceDimensions: '${state.originalWidth}x${state.originalHeight}',
        codecUsed: result?.codecUsed,
        qualityUsed: result?.qualityUsed,
        outputDimensions: result != null ? '${result.width}x${result.height}' : null,
        outputSizeKb: result != null ? (result.sizeBytes.toInt() / 1000).round() : null,
        pixelsProcessed: (state.originalWidth ?? 0) * (state.originalHeight ?? 0),
        resizeFilterType: applyMetrics.resizeFilterType,
      );

      if (result == null || filePath == null) return;

      final resultSizeKb = (result.bytes.length / 1000).round();
      final codec = _getActiveCodec(snapshot);
      final metadata = ExportMetadata(
        sizeKb: resultSizeKb,
        dimensions: '${result.width}x${result.height}',
        codec: codec,
        quality: result.qualityUsed ?? 100.0,
      );

      // We store the export file path in the cache so it can be retrieved for saving/sharing,
      // but we do NOT store the full-res preview bytes to save memory.
      optimizationCache.put(fullResHash, CachedResult(
        previewBytes: Uint8List(0), // Don't cache massive full-res byte array
        sizeKb: resultSizeKb,
        exportFilePath: filePath,
        metadata: metadata,
      ));

      if (_backgroundExportHash != fullResHash) {
        // Discard obsolete result to prevent UI flicker
        stopwatch.stop();
        _log.logExportQueueUpdate(action: 'cancelled', depth: _activeExportJobs, hash: fullResHash);
        return;
      }

      try {
        state = state.copyWith(currentExportMetadata: metadata);

        // PILELINE VERIFICATION CHECK
        if (previewResult != null) {
          final pQual = previewResult.qualityUsed ?? 100.0;
          final eQual = result.qualityUsed ?? 100.0;
          final qDiff = (pQual - eQual).abs();
          
          if (previewResult.codecUsed != result.codecUsed || qDiff > 10.0) {
            _log.log('PIPELINE_CONFIGURATION_MISMATCH', {
              'preview_codec': previewResult.codecUsed,
              'preview_quality': pQual,
              'export_codec': result.codecUsed,
              'export_quality': eQual,
              'target_size_kb': snapshot.compressState.exportMode == ExportMode.targetSize 
                  ? snapshot.compressState.targetSizeSettings.targetSizeKb : null,
              'difference': qDiff,
            });
          }
        }

      } catch (_) {}

      stopwatch.stop();
      _log.logBgExportCompleted(
        hash: fullResHash, 
        timeMs: stopwatch.elapsedMilliseconds, 
        sizeKb: resultSizeKb, 
        activeExportJobs: _activeExportJobs
      );
    } catch (e) {
      _log.logError(context: 'backgroundExport', error: e.toString());
    } finally {
      _activeExportJobs--;
      try {
        state = state.copyWith(isExportingBackground: false);
      } catch (_) {}
    }
  }

  /// Push a snapshot to history, enforcing _maxHistoryEntries limit.
  void _pushHistory(SessionSnapshot snapshot, String reason) {
    var newHistory = state.history.sublist(0, state.historyIndex + 1)..add(snapshot);
    if (newHistory.length > _maxHistoryEntries) {
      newHistory = newHistory.sublist(newHistory.length - _maxHistoryEntries);
    }
    final historyIndex = newHistory.length - 1;

    state = state.copyWith(
      history: newHistory,
      historyIndex: historyIndex,
      workingSnapshot: snapshot,
      isOptimizing: false,
    );
    
    ref.read(performanceProvider.notifier).updateHistoryCount(newHistory.length);

    _log.logSnapshotCreated(
      reason: reason,
      hash: snapshot.optimizationHash ?? 'none',
      historySize: newHistory.length,
      historyIndex: historyIndex,
      operationCount: snapshot.operations.length,
    );
  }

  // ---- Hashing ----

  String _generateOpsHash(List<EditOperation> ops) {
    if (ops.isEmpty) return 'empty';
    return ops.map((e) => e.toString()).join('|');
  }

  /// Full-resolution content hash (used for export cache).
  String _generateHash(SessionSnapshot snapshot) {
    final opsHash = _generateOpsHash(snapshot.operations);
    final mode = snapshot.compressState.exportMode;
    if (mode == ExportMode.targetSize) {
      final s = snapshot.compressState.targetSizeSettings;
      return '${opsHash}_${s.codec}_${mode}_${s.targetSizeKb}';
    } else {
      final s = snapshot.compressState.qualitySettings;
      return '${opsHash}_${s.codec}_${mode}_${s.quality}_${s.effort}_${s.lossless}_${s.reducePalette}';
    }
  }

  /// Preview-resolution content hash.
  String _generatePreviewHash(SessionSnapshot snapshot) {
    return 'p${_maxPreviewDimension}_${_generateHash(snapshot)}';
  }

  ImageCodec _getActiveCodec(SessionSnapshot snapshot) {
    return snapshot.compressState.exportMode == ExportMode.targetSize
        ? snapshot.compressState.targetSizeSettings.codec
        : snapshot.compressState.qualitySettings.codec;
  }

  String _codecToExtension(ImageCodec codec) {
    switch (codec) {
      case ImageCodec.mozJpeg: return 'jpg';
      case ImageCodec.oxiPng: return 'png';
      case ImageCodec.webP: return 'webp';
      case ImageCodec.avif: return 'avif';
    }
  }

  Future<ProcessedImage?> _runOptimization(SessionSnapshot snapshot, {bool isPreview = false}) async {
    final mode = snapshot.compressState.exportMode;
    
    if (mode == ExportMode.targetSize) {
      final s = snapshot.compressState.targetSizeSettings;
      if (s.targetSizeKb == null) {
         return await state.engine!.encodeMozjpeg(quality: snapshot.compressState.qualitySettings.quality);
      }
      if (isPreview) {
        // PROPORTIONAL TARGET SIZING:
        // Instead of hardcoding quality, scale the target bytes proportionally 
        // to the proxy area so that the binary search selects a nearly identical quality
        // to the full-resolution export, ensuring visual parity.
        final proxyScale = await state.engine!.getProxyScaleFactor();
        final areaRatio = 1.0 / (proxyScale * proxyScale);
        final proxyTargetBytes = (s.targetSizeKb! * 1024 * areaRatio).round();
        
        return await state.engine!.encodeTargetSize(
          codec: s.codec,
          targetBytes: BigInt.from(proxyTargetBytes),
        );
      }
      return await state.engine!.encodeTargetSize(
        codec: s.codec,
        targetBytes: BigInt.from(s.targetSizeKb! * 1024),
      );
    } else {
      final s = snapshot.compressState.qualitySettings;
      switch (s.codec) {
        case ImageCodec.mozJpeg:
          return await state.engine!.encodeMozjpeg(quality: s.quality);
        case ImageCodec.oxiPng:
          return await state.engine!.encodeOxipng();
        case ImageCodec.webP:
          return await state.engine!.encodeWebp(quality: s.quality);
        case ImageCodec.avif:
          return await state.engine!.encodeAvif(quality: s.quality);
      }
    }
  }

  // ---- Image Loading ----

  Future<void> loadImage(String path, int originalSizeBytes) async {
    state = state.copyWith(isLoading: true, error: null);
    final stopwatch = Stopwatch()..start();
    try {
      final cacheStart = Stopwatch()..start();
      optimizationCache.clear();
      _log.log('profiling_cache_clear', {'time_ms': cacheStart.elapsedMilliseconds});

      final ffiStart0 = Stopwatch()..start();
      final engine = await EditorEngine.loadFromPath(path: path);
      final ffiCallMs0 = ffiStart0.elapsedMilliseconds;
      _log.logFfiProfile(ffiCallMs: ffiCallMs0, ffiReturnMs: 0, bytesSentToRust: path.length, bytesReceivedFromRust: 0);

      final w = engine.getWidth();
      final h = engine.getHeight();

      final ffiStart1 = Stopwatch()..start();
      // Apply operations to the proxy image to get the initial preview
      await engine.applyOperations(operations: [], isExport: false);
      final originalImg = await engine.encodeMozjpeg(quality: 75.0);
      final ffiCallMs1 = ffiStart1.elapsedMilliseconds;
      _log.logFfiProfile(ffiCallMs: ffiCallMs1, ffiReturnMs: 0, bytesSentToRust: 0, bytesReceivedFromRust: originalImg.bytes.length);

      final fileStat = await File(path).stat();
      _log.log('original_file_stat', {
        'path': path,
        'size_bytes': fileStat.size,
        'size_kb': (fileStat.size / 1000).round(),
        'size_mb': (fileStat.size / 1000 / 1000).toStringAsFixed(2),
      });

      final initialSnapshot = const SessionSnapshot();
      
      // Seed the cache with the initial preview
      final hash = _generatePreviewHash(initialSnapshot);
      optimizationCache.put(hash, CachedResult(
        previewBytes: Uint8List.fromList(originalImg.bytes),
        sizeKb: (originalImg.sizeBytes.toInt() / 1000).round(),
        exportFilePath: '',
      ));
      
      final initialSnapshotWithCache = initialSnapshot.copyWith(optimizationHash: hash);

      state = state.copyWith(
        originalFilePath: path,
        engine: engine,
        originalSizeBytes: fileStat.size,
        originalWidth: w,
        originalHeight: h,
        history: [initialSnapshotWithCache],
        historyIndex: 0,
        workingSnapshot: initialSnapshotWithCache,
        isLoading: false,
        currentExportMetadata: null,
      );

      final uiStart = Stopwatch()..start();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _log.logUiProfile(uiRebuildMs: uiStart.elapsedMilliseconds);
      });

      stopwatch.stop();
      final metrics = await engine.getLoadMetrics();
      _log.logDetailedImageLoad(
        fileReadMs: metrics?.fileReadMs ?? 0,
        jpegDecodeMs: metrics?.jpegDecodeMs ?? 0,
        exifParseMs: metrics?.exifParseMs ?? 0,
        originalImageInitMs: metrics?.originalImageInitMs ?? 0,
        proxyGenerationMs: 0,
        previewEncodeMs: originalImg.encodeTimeMs,
        previewTransferMs: ffiCallMs1 - originalImg.encodeTimeMs,
        uiUpdateMs: 0, // Profiled asynchronously
        totalLoadMs: stopwatch.elapsedMilliseconds,
        sourceUsed: 'FULL_RES',
        codecUsed: originalImg.codecUsed,
        qualityUsed: originalImg.qualityUsed,
        outputDimensions: '${originalImg.width}x${originalImg.height}',
        outputSizeKb: (originalImg.sizeBytes.toInt() / 1000).round(),
        pixelsProcessed: w * h,
      );

      _log.logWorkProfile(
        imageDimensions: '${w}x$h',
        previewDimensions: '${w}x$h',
        sourceUsed: 'FULL_RES',
      );

      await _commitSnapshot(initialSnapshot, "Initial Load");
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      _log.logError(context: 'loadImage', error: e.toString());
    }
  }

  // ---- Undo / Redo ----

  void undo() {
    if (!state.canUndo) return;
    final stopwatch = Stopwatch()..start();
    final oldIndex = state.historyIndex;
    final newIndex = oldIndex - 1;
    final snapshot = state.history[newIndex];
    
    _log.log('undo_revision_changed', {'active_revision_id': newIndex});

    state = state.copyWith(
      historyIndex: newIndex,
      workingSnapshot: snapshot,
      clearExportMetadata: true,
    );
    
    ref.read(performanceProvider.notifier).updateHistoryCount(state.history.length);
    
    // Check if cache contains the restored preview
    final previewHash = snapshot.optimizationHash;
    final fullResHash = snapshot.fullResHash;
    final previewFound = previewHash != null && optimizationCache.containsKey(previewHash);
    final fullResFound = fullResHash != null && optimizationCache.containsKey(fullResHash);
    
    _log.log('cached_metadata_found', {
      'preview_found': previewFound, 
      'full_res_found': fullResFound,
      'preview_hash': previewHash,
    });

    if (!previewFound) {
      // Re-run optimization if cache missed
      _runOptimization(snapshot, isPreview: true);
    }
    if (!fullResFound) {
      // Re-run background export if cache missed
      _scheduleBackgroundExport(snapshot, 'Undo Restored');
    }

    stopwatch.stop();
    _log.logUndo(fromIndex: oldIndex, toIndex: newIndex, hash: snapshot.optimizationHash, latencyMs: stopwatch.elapsedMilliseconds);
  }

  void redo() {
    if (!state.canRedo) return;
    final stopwatch = Stopwatch()..start();
    final oldIndex = state.historyIndex;
    final newIndex = oldIndex + 1;
    final snapshot = state.history[newIndex];
    
    _log.log('redo_revision_changed', {'active_revision_id': newIndex});

    state = state.copyWith(
      historyIndex: newIndex,
      workingSnapshot: snapshot,
      clearExportMetadata: true,
    );
    
    ref.read(performanceProvider.notifier).updateHistoryCount(state.history.length);
    
    // Check if cache contains the restored preview
    final previewHash = snapshot.optimizationHash;
    final fullResHash = snapshot.fullResHash;
    final previewFound = previewHash != null && optimizationCache.containsKey(previewHash);
    final fullResFound = fullResHash != null && optimizationCache.containsKey(fullResHash);
    
    _log.log('cached_metadata_found', {
      'preview_found': previewFound, 
      'full_res_found': fullResFound,
      'preview_hash': previewHash,
    });

    if (!previewFound) {
      _runOptimization(snapshot, isPreview: true);
    }
    if (!fullResFound) {
      _scheduleBackgroundExport(snapshot, 'Redo Restored');
    }

    stopwatch.stop();
    _log.logRedo(fromIndex: oldIndex, toIndex: newIndex, hash: snapshot.optimizationHash, latencyMs: stopwatch.elapsedMilliseconds);
  }

  // ---- Export (always full resolution) ----

  Future<String?> exportImage() async {
    if (state.engine == null || state.workingSnapshot == null) return null;
    
    final stopwatch = Stopwatch()..start();
    final snapshot = state.workingSnapshot!;
    final fullResHash = _generateHash(snapshot);
    
    // Wait for any in-progress background export for this hash
    if (_backgroundExportHash == fullResHash && _backgroundExportFuture != null) {
      _log.log('export_waiting_bg', {'hash': fullResHash});
      await _backgroundExportFuture;
    }

    // Check global cache for existing full-res export file
    final cached = optimizationCache.get(fullResHash);
    if (cached != null) {
      final file = File(cached.exportFilePath);
      if (await file.exists()) {
        stopwatch.stop();
        ref.read(performanceProvider.notifier).recordExport(
          timeMs: stopwatch.elapsedMilliseconds, 
          reason: "Cache Hit",
        );

        return cached.exportFilePath;
      }
    }

    // No full-res cached — generate synchronously
    try {
      _log.log('export_full_res_start', {'hash': fullResHash});

      await state.engine!.applyOperations(operations: snapshot.operations, isExport: true);

      final result = await _runOptimization(snapshot, isPreview: false);
      if (result == null) return null;

      final codec = _getActiveCodec(snapshot);
      final ext = _codecToExtension(codec);

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/export_${DateTime.now().millisecondsSinceEpoch}.$ext');
      await file.writeAsBytes(result.bytes);

      optimizationCache.put(fullResHash, CachedResult(
        previewBytes: Uint8List.fromList(result.bytes),
        sizeKb: (result.bytes.length / 1024).round(),
        exportFilePath: file.path,
      ));

      stopwatch.stop();
      ref.read(performanceProvider.notifier).recordExport(
        timeMs: stopwatch.elapsedMilliseconds, 
        reason: "Full-Res Export",
      );


      return file.path;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      _log.logError(context: 'exportImage', error: e.toString());
      return null;
    }
  }

  // ---- Utility ----

  void toggleOriginal() {
    state = state.copyWith(showOriginal: !state.showOriginal);
  }

  void setCropping(bool cropping) {
    state = state.copyWith(isCropping: cropping);
  }

  void setTool(EditorTool tool) {
    final oldTool = state.activeTool;
    state = state.copyWith(
      activeTool: tool,
      isCropping: tool == EditorTool.edit,
    );
    _log.logToolSwitch(from: oldTool.name, to: tool.name);
  }

  void reset() {
    _log.logSessionEnd();
    _log.log('session_reset');
    _activeOptimizationHash = null;
    _activeOptimizationCompleter = null;
    _exportDebounceTimer?.cancel();
    _exportDebounceTimer = null;
    _backgroundExportFuture = null;
    _backgroundExportHash = null;
    optimizationCache.clear();
    state = EditorState();
  }
}

final editorProvider = NotifierProvider<EditorNotifier, EditorState>(
  EditorNotifier.new,
);
