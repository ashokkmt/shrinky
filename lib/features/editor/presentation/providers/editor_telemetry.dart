import 'dart:io';
import 'package:shrinky/core/telemetry/telemetry_config.dart';
import 'package:shrinky/core/telemetry/telemetry.dart';
import 'package:shrinky/core/telemetry/telemetry_event.dart';
import 'dart:developer' as developer;

class EditorTelemetry {
  EditorTelemetry._();
  static final EditorTelemetry instance = EditorTelemetry._();

  final Map<String, developer.TimelineTask> _activeSpans = {};

  bool get isActive => TelemetryConfig.enableJsonl;

  int _peakMemoryMb = 0;
  int _cacheHits = 0;
  int _cacheMisses = 0;
  int _cacheEvictions = 0;
  int _cacheBytesSaved = 0;
  int _footerUpdateCount = 0;

  void log(String event, [Map<String, dynamic>? data]) {
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.profile,
      event: event,
      data: data ?? <String, dynamic>{},
    );
  }
  
  void startSpan(String spanName) {
    if (_activeSpans.containsKey(spanName)) return;
    final task = developer.TimelineTask()..start(spanName);
    _activeSpans[spanName] = task;
  }

  void endSpan(String spanName) {
    _activeSpans[spanName]?.finish();
    _activeSpans.remove(spanName);
  }

  void logDetailedImageLoad({
    required int fileReadMs,
    required int jpegDecodeMs,
    required int exifParseMs,
    required int originalImageInitMs,
    required int proxyGenerationMs,
    required int previewEncodeMs,
    required int previewTransferMs,
    required int uiUpdateMs,
    required int totalLoadMs,
    String? sourceUsed,
    String? codecUsed,
    double? qualityUsed,
    String? outputDimensions,
    int? outputSizeKb,
    int? pixelsProcessed,
  }) {
    log('detailed_image_load', {
      'file_read_ms': fileReadMs,
      'jpeg_decode_ms': jpegDecodeMs,
      'exif_parse_ms': exifParseMs,
      'original_image_init_ms': originalImageInitMs,
      'proxy_generation_ms': proxyGenerationMs,
      'preview_encode_ms': previewEncodeMs,
      'preview_transfer_ms': previewTransferMs,
      'ui_update_ms': uiUpdateMs,
      'total_load_ms': totalLoadMs,
      'source_used': sourceUsed,
      'codec_used': codecUsed,
      'quality_used': qualityUsed,
      'output_dimensions': outputDimensions,
      'output_size_kb': outputSizeKb,
      'pixels_processed': pixelsProcessed,
      'memory_mb': getMemoryMb(),
    });
  }

  void logDetailedPreviewPipeline({
    required int applyEditsMs,
    required int applyCropMs,
    required int applyRotateMs,
    required int applyFlipMs,
    required int applyStraightenMs,
    required int applyResizeMs,
    required int cloneOriginalMs,
    required int previewScaleMs,
    required int previewEncodeMs,
    required int previewTransferMs,
    required int previewDecodeMs,
    required int uiRefreshMs,
    required int totalPreviewMs,
    String? sourceUsed,
    String? sourceDimensions,
    String? codecUsed,
    double? qualityUsed,
    String? outputDimensions,
    int? outputSizeKb,
    int? pixelsProcessed,
    String? resizeFilterType,
  }) {
    log('detailed_preview_pipeline', {
      'apply_edits_ms': applyEditsMs,
      'apply_crop_ms': applyCropMs,
      'apply_rotate_ms': applyRotateMs,
      'apply_flip_ms': applyFlipMs,
      'apply_straighten_ms': applyStraightenMs,
      'apply_resize_ms': applyResizeMs,
      'clone_original_ms': cloneOriginalMs,
      'resize_filter_type': resizeFilterType,
      'preview_scale_ms': previewScaleMs,
      'preview_encode_ms': previewEncodeMs,
      'preview_transfer_ms': previewTransferMs,
      'preview_decode_ms': previewDecodeMs,
      'ui_refresh_ms': uiRefreshMs,
      'total_preview_ms': totalPreviewMs,
      'source_used': sourceUsed,
      'source_dimensions': sourceDimensions,
      'codec_used': codecUsed,
      'quality_used': qualityUsed,
      'output_dimensions': outputDimensions,
      'output_size_kb': outputSizeKb,
      'pixels_processed': pixelsProcessed,
    });
  }

  void logDetailedExportPipeline({
    required int applyFullMs,
    required int applyCropMs,
    required int applyRotateMs,
    required int applyFlipMs,
    required int applyStraightenMs,
    required int applyResizeMs,
    required int cloneOriginalMs,
    required int encodeFullMs,
    required int fileWriteMs,
    required int queueWaitMs,
    required int processingMs,
    required int totalExportMs,
    String? sourceUsed,
    String? sourceDimensions,
    String? codecUsed,
    double? qualityUsed,
    String? outputDimensions,
    int? outputSizeKb,
    int? pixelsProcessed,
    String? resizeFilterType,
  }) {
    log('detailed_export_pipeline', {
      'apply_full_ms': applyFullMs,
      'apply_crop_ms': applyCropMs,
      'apply_rotate_ms': applyRotateMs,
      'apply_flip_ms': applyFlipMs,
      'apply_straighten_ms': applyStraightenMs,
      'apply_resize_ms': applyResizeMs,
      'clone_original_ms': cloneOriginalMs,
      'resize_filter_type': resizeFilterType,
      'encode_full_ms': encodeFullMs,
      'file_write_ms': fileWriteMs,
      'queue_wait_ms': queueWaitMs,
      'processing_ms': processingMs,
      'total_export_ms': totalExportMs,
      'source_used': sourceUsed,
      'source_dimensions': sourceDimensions,
      'codec_used': codecUsed,
      'quality_used': qualityUsed,
      'output_dimensions': outputDimensions,
      'output_size_kb': outputSizeKb,
      'pixels_processed': pixelsProcessed,
    });
  }

  void logTargetSizeIteration({
    required int iterationNumber,
    required double qualityUsed,
    required int encodedSizeKb,
    required int iterationTimeMs,
    required int distanceFromTarget,
    required bool isBestCandidateUpdate,
  }) {
    log('target_size_iteration', {
      'iteration_number': iterationNumber,
      'quality_used': qualityUsed,
      'encoded_size_kb': encodedSizeKb,
      'iteration_time_ms': iterationTimeMs,
      'distance_from_target_kb': distanceFromTarget,
      'is_best_candidate_update': isBestCandidateUpdate,
    });
    if (isBestCandidateUpdate) {
      log('best_candidate_updated', {
        'best_candidate_size': encodedSizeKb,
        'best_candidate_quality': qualityUsed,
      });
    }
  }

  void logTargetSizeSummary({
    required int targetSizeTotalMs,
    required int targetIterations,
    required int finalSelectedSizeKb,
    required double finalSelectedQuality,
  }) {
    log('target_size_summary', {
      'target_size_total_ms': targetSizeTotalMs,
      'target_iterations': targetIterations,
      'final_selected_size_kb': finalSelectedSizeKb,
      'final_selected_quality': finalSelectedQuality,
    });
    log('final_selected_candidate', {
      'final_selected_size': finalSelectedSizeKb,
      'final_selected_quality': finalSelectedQuality,
    });
  }

  void logFfiProfile({
    required int ffiCallMs,
    required int ffiReturnMs,
    required int bytesSentToRust,
    required int bytesReceivedFromRust,
  }) {
    log('ffi_profile', {
      'ffi_call_ms': ffiCallMs,
      'ffi_return_ms': ffiReturnMs,
      'bytes_sent_to_rust': bytesSentToRust,
      'bytes_received_from_rust': bytesReceivedFromRust,
    });
  }

  void logCacheProfile({
    required bool previewCacheHit,
    required bool exportCacheHit,
    required String cacheKey,
    required int cacheMemoryMb,
    int bytesSaved = 0,
  }) {
    if (previewCacheHit) {
      _cacheHits++;
      _cacheBytesSaved += bytesSaved;
      log('preview_cache_hit', {'preview_cache_key': cacheKey, 'cache_memory_mb': cacheMemoryMb, 'bytes_saved': bytesSaved});
    } else {
      _cacheMisses++;
      log('preview_cache_miss', {'preview_cache_key': cacheKey, 'cache_memory_mb': cacheMemoryMb});
    }
  }

  void logBgExportStarted({required String hash, required String reason, required int activeExportJobs}) {
    log('bg_export_started', {'hash': hash, 'reason': reason, 'active_export_jobs': activeExportJobs});
  }

  void logBgExportCompleted({required String hash, required int timeMs, required int sizeKb, required int activeExportJobs}) {
    log('bg_export_completed', {'hash': hash, 'time_ms': timeMs, 'size_kb': sizeKb, 'active_export_jobs': activeExportJobs, 'memory_mb': getMemoryMb()});
  }

  void logBgExportCancelled({required String hash, required String reason, required int activeExportJobs}) {
    log('bg_export_cancelled', {'hash': hash, 'reason': reason, 'active_export_jobs': activeExportJobs});
  }

  void logWorkProfile({
    required String imageDimensions,
    required String previewDimensions,
    required String sourceUsed,
  }) {
    log('work_profile', {
      'image_dimensions': imageDimensions,
      'preview_dimensions': previewDimensions,
      'source_used': sourceUsed,
    });
  }

  void logCacheEviction({required String hash, required int cacheEntries, required int cacheMemoryMb}) {
    _cacheEvictions++;
    log('cache_eviction', {'evicted_hash': hash, 'remaining_entries': cacheEntries, 'remaining_memory_mb': cacheMemoryMb});
  }

  void logUiProfile({
    required int uiRebuildMs,
    int? frameDropCount,
  }) {
    log('ui_profile', {
      'ui_rebuild_ms': uiRebuildMs,
      'frame_drop_count': frameDropCount,
    });
  }

  void logUndo({required int fromIndex, required int toIndex, String? hash, required int latencyMs}) {
    log('undo', {
      'from_index': fromIndex,
      'to_index': toIndex,
      'restored_hash': hash,
      'latency_ms': latencyMs,
    });
  }

  void logRedo({required int fromIndex, required int toIndex, String? hash, required int latencyMs}) {
    log('redo', {
      'from_index': fromIndex,
      'to_index': toIndex,
      'restored_hash': hash,
      'latency_ms': latencyMs,
    });
  }

  void logSnapshotCreated({
    required String reason,
    required String hash,
    required int historySize,
    required int historyIndex,
    required int operationCount,
  }) {
    log('snapshot_created', {
      'reason': reason,
      'hash': hash,
      'history_size': historySize,
      'history_index': historyIndex,
      'operation_count': operationCount,
    });
  }

  void logToolSwitch({required String from, required String to}) {
    log('tool_switch', {'from': from, 'to': to});
  }

  void logModeSwitch({required String panel, required String from, required String to}) {
    log('mode_switch', {'panel': panel, 'from': from, 'to': to});
  }

  void logSave({required int timeMs, required String result}) {
    log('save', {'time_ms': timeMs, 'result': result, 'memory_mb': getMemoryMb()});
  }

  void logShare({required int timeMs, required String result}) {
    log('share', {'time_ms': timeMs, 'result': result, 'memory_mb': getMemoryMb()});
  }

  void logTargetSizeInputFocus({required bool hasFocus}) {
    if (hasFocus) {
      log('target_size_input_focus', {});
    } else {
      log('target_size_input_blur', {});
    }
  }

  void logTargetSizeValueChanged({required String val}) {
    log('target_size_value_changed', {'value': val});
  }

  void logTargetSizeValueCommitted({required int kb}) {
    log('target_size_value_committed', {'kb': kb});
  }

  void logExportQueueUpdate({required String action, required int depth, String? hash, String? replacedHash}) {
    if (action == 'cancelled') {
      log('export_job_cancelled', {'hash': hash, 'depth': depth});
    } else if (action == 'replaced') {
      log('export_job_replaced', {'old_hash': replacedHash, 'new_hash': hash, 'depth': depth});
    } else {
      log('export_queue_depth', {'depth': depth, 'action': action, 'hash': hash});
    }
  }

  void logFooterOptSizeSource({required String source, required int valueKb}) {
    _footerUpdateCount++;
    log('footer_opt_size_source', {'source': source, 'value_kb': valueKb});
  }

  void logError({required String context, required String error}) {
    Telemetry.log(
      level: TelemetryLevel.error,
      category: TelemetryCategory.app,
      event: 'error',
      data: {'context': context, 'error': error, 'memory_mb': getMemoryMb()},
    );
  }

  void logMemorySnapshot() {
    final rss = ProcessInfo.currentRss;
    log('memory_snapshot', {
      'rss_bytes': rss,
      'rss_mb': (rss / 1024 / 1024).round(),
    });
  }

  static int getMemoryMb() {
    try {
      final mb = (ProcessInfo.currentRss / 1024 / 1024).round();
      if (mb > instance._peakMemoryMb) {
        instance._peakMemoryMb = mb;
      }
      return mb;
    } catch (_) {
      return -1;
    }
  }

  void logSessionEnd() {
    final totalRequests = _cacheHits + _cacheMisses;
    final hitRate = totalRequests > 0 ? _cacheHits / totalRequests : 0.0;
    final missRate = totalRequests > 0 ? _cacheMisses / totalRequests : 0.0;
    final evictionRate = totalRequests > 0 ? _cacheEvictions / totalRequests : 0.0;

    log('session_end', {
      'peak_memory_mb': _peakMemoryMb,
      'cache_hit_rate': hitRate,
      'cache_miss_rate': missRate,
      'cache_eviction_rate': evictionRate,
      'cache_bytes_saved': _cacheBytesSaved,
      'footer_update_count': _footerUpdateCount,
    });

    // Reset metrics for the next session
    _peakMemoryMb = 0;
    _cacheHits = 0;
    _cacheMisses = 0;
    _cacheEvictions = 0;
    _cacheBytesSaved = 0;
    _footerUpdateCount = 0;
  }
}
