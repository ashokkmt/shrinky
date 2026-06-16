import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PerformanceMetrics {
  final int previewRenders;
  final int exportRenders;
  final int cacheHits;
  final int optimizationCount;
  
  final int lastOptimizationTimeMs;
  final int lastExportTimeMs;

  // Cache metrics
  final int cacheEntries;
  final int cacheMemoryMb;

  // History metrics
  final int historySnapshotCount;

  final List<String> renderReasons;

  const PerformanceMetrics({
    this.previewRenders = 0,
    this.exportRenders = 0,
    this.cacheHits = 0,
    this.optimizationCount = 0,
    this.lastOptimizationTimeMs = 0,
    this.lastExportTimeMs = 0,
    this.cacheEntries = 0,
    this.cacheMemoryMb = 0,
    this.historySnapshotCount = 0,
    this.renderReasons = const [],
  });

  /// Cache hit ratio as a percentage (0-100).
  int get cacheHitRatio {
    final total = optimizationCount + cacheHits;
    if (total == 0) return 0;
    return (cacheHits * 100 / total).round();
  }

  PerformanceMetrics copyWith({
    int? previewRenders,
    int? exportRenders,
    int? cacheHits,
    int? optimizationCount,
    int? lastOptimizationTimeMs,
    int? lastExportTimeMs,
    int? cacheEntries,
    int? cacheMemoryMb,
    int? historySnapshotCount,
    List<String>? renderReasons,
  }) {
    return PerformanceMetrics(
      previewRenders: previewRenders ?? this.previewRenders,
      exportRenders: exportRenders ?? this.exportRenders,
      cacheHits: cacheHits ?? this.cacheHits,
      optimizationCount: optimizationCount ?? this.optimizationCount,
      lastOptimizationTimeMs: lastOptimizationTimeMs ?? this.lastOptimizationTimeMs,
      lastExportTimeMs: lastExportTimeMs ?? this.lastExportTimeMs,
      cacheEntries: cacheEntries ?? this.cacheEntries,
      cacheMemoryMb: cacheMemoryMb ?? this.cacheMemoryMb,
      historySnapshotCount: historySnapshotCount ?? this.historySnapshotCount,
      renderReasons: renderReasons ?? this.renderReasons,
    );
  }
}

class PerformanceNotifier extends Notifier<PerformanceMetrics> {
  int _peakRss = 0;

  @override
  PerformanceMetrics build() {
    return const PerformanceMetrics();
  }

  void recordOptimization({
    required int timeMs, 
    required String reason,
    int cacheEntries = 0,
    int cacheMemoryMb = 0,
  }) {
    final newReasons = List<String>.from(state.renderReasons)..insert(0, '⚙️ $reason (${timeMs}ms)');
    if (newReasons.length > 8) newReasons.removeLast();

    state = state.copyWith(
      previewRenders: state.previewRenders + 1,
      optimizationCount: state.optimizationCount + 1,
      lastOptimizationTimeMs: timeMs,
      cacheEntries: cacheEntries,
      cacheMemoryMb: cacheMemoryMb,
      renderReasons: newReasons,
    );
  }

  void recordExport({required int timeMs, required String reason}) {
    final newReasons = List<String>.from(state.renderReasons)..insert(0, '📤 $reason (${timeMs}ms)');
    if (newReasons.length > 8) newReasons.removeLast();

    state = state.copyWith(
      exportRenders: state.exportRenders + 1,
      lastExportTimeMs: timeMs,
      renderReasons: newReasons,
    );
  }

  void recordCacheHit({required String reason}) {
    final newReasons = List<String>.from(state.renderReasons)..insert(0, '✅ $reason');
    if (newReasons.length > 8) newReasons.removeLast();

    state = state.copyWith(
      cacheHits: state.cacheHits + 1,
      renderReasons: newReasons,
    );
  }

  void updateHistoryCount(int count) {
    state = state.copyWith(historySnapshotCount: count);
  }

  int getCurrentMemoryMb() {
    final rss = ProcessInfo.currentRss;
    if (rss > _peakRss) _peakRss = rss;
    return (rss / 1024 / 1024).round();
  }

  int getPeakMemoryMb() {
    return (_peakRss / 1024 / 1024).round();
  }
}

final performanceProvider = NotifierProvider<PerformanceNotifier, PerformanceMetrics>(
  PerformanceNotifier.new,
);
