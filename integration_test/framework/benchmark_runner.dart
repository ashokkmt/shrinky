import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/src/rust/api/editor.dart';
import 'package:shrinky/core/telemetry/telemetry.dart';
import 'package:shrinky/core/telemetry/telemetry_event.dart';

import 'memory_monitor.dart';

class BenchmarkRunner {
  final ProviderContainer container;
  final MemoryMonitor memoryMonitor;

  BenchmarkRunner({
    required this.container,
    required this.memoryMonitor,
  });

  EditorNotifier get _notifier => container.read(editorProvider.notifier);
  EditorState get _state => container.read(editorProvider);

  /// Waits for the provider to finish all async work.
  Future<void> _waitForIdle() async {
    int waitMs = 0;
    while (_state.isLoading || _state.isOptimizing || _state.isExportingBackground) {
      await Future.delayed(const Duration(milliseconds: 50));
      waitMs += 50;
      if (waitMs > 120000) {
        debugPrint('WARNING: _waitForIdle timed out after 120s');
        break;
      }
    }
  }

  // ──────────────────────────────────────────────────
  // Image Load Benchmark
  // ──────────────────────────────────────────────────

  Future<void> runLoadBenchmark(String imagePath, {int iterations = 3}) async {
    for (int i = 0; i < iterations; i++) {
      final sw = Stopwatch()..start();
      final size = 0; // Test mock size
      await _notifier.loadImage(imagePath, size);
      await _waitForIdle();
      sw.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'image_load_total_ms',
        data: {'time_ms': sw.elapsedMilliseconds},
      );
      debugPrint('  Load #$i: ${sw.elapsedMilliseconds}ms');
    }
  }

  // ──────────────────────────────────────────────────
  // Preview Generation Benchmark
  // ──────────────────────────────────────────────────

  Future<void> runPreviewBenchmark({int iterations = 5}) async {
    final ops = [
      [EditOperation.rotate(degrees: 90)],
      [EditOperation.flip(horizontal: true, vertical: false)],
      [EditOperation.crop(x: 100, y: 100, width: 3000, height: 2000)],
      [EditOperation.rotate(degrees: 180)],
      [EditOperation.flip(horizontal: false, vertical: true)],
    ];

    for (int i = 0; i < iterations; i++) {
      final op = ops[i % ops.length];
      final sw = Stopwatch()..start();
      await _notifier.addOperations(op);
      await _waitForIdle();
      sw.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'preview_generation_ms',
        data: {'time_ms': sw.elapsedMilliseconds},
      );
      debugPrint('  Preview #$i: ${sw.elapsedMilliseconds}ms');
    }
  }

  // ──────────────────────────────────────────────────
  // Undo / Redo Benchmark
  // ──────────────────────────────────────────────────

  Future<void> runHistoryBenchmark({int iterations = 10}) async {
    for (int i = 0; i < iterations; i++) {
      final swUndo = Stopwatch()..start();
      _notifier.undo();
      await _waitForIdle();
      swUndo.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'undo_latency_ms',
        data: {'time_ms': swUndo.elapsedMilliseconds},
      );

      final swRedo = Stopwatch()..start();
      _notifier.redo();
      await _waitForIdle();
      swRedo.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'redo_latency_ms',
        data: {'time_ms': swRedo.elapsedMilliseconds},
      );
    }
  }

  // ──────────────────────────────────────────────────
  // Export Benchmark
  // ──────────────────────────────────────────────────

  Future<void> runExportBenchmark({int iterations = 3}) async {
    for (int i = 0; i < iterations; i++) {
      await _notifier.submitExportSettings(CompressState(
        qualitySettings: QualitySettings(quality: 75.0 + i * 5),
        exportMode: ExportMode.quality,
      ));

      final sw = Stopwatch()..start();
      await _waitForIdle();
      sw.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'export_generation_ms',
        data: {'time_ms': sw.elapsedMilliseconds},
      );
      debugPrint('  Export #$i: ${sw.elapsedMilliseconds}ms');
    }
  }

  // ──────────────────────────────────────────────────
  // Compression: Target Size Benchmark
  // ──────────────────────────────────────────────────

  Future<void> runTargetSizeBenchmark() async {
    final targets = [200, 500, 1024]; // KB

    for (final targetKb in targets) {
      final sw = Stopwatch()..start();
      await _notifier.submitExportSettings(CompressState(
        exportMode: ExportMode.targetSize,
        targetSizeSettings: TargetSizeSettings(targetSizeKb: targetKb),
      ));
      await _waitForIdle();
      sw.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'target_size_${targetKb}kb_ms',
        data: {'time_ms': sw.elapsedMilliseconds},
      );
      debugPrint('  TargetSize ${targetKb}KB: ${sw.elapsedMilliseconds}ms');
    }
  }

  // ──────────────────────────────────────────────────
  // Export Cache Validation
  // ──────────────────────────────────────────────────

  Future<void> runCacheValidation() async {
    // Set quality and wait for export
    await _notifier.submitExportSettings(CompressState(
      qualitySettings: QualitySettings(quality: 80.0),
      exportMode: ExportMode.quality,
    ));
    await _waitForIdle();

    var sw = Stopwatch()..start();
    await _notifier.exportImage();
    sw.stop();
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.benchmark,
      event: 'cache_save_1_ms',
      data: {'time_ms': sw.elapsedMilliseconds},
    );
    debugPrint('  CacheSave1: ${sw.elapsedMilliseconds}ms');

    // Save 2 — should also be cache hit
    sw = Stopwatch()..start();
    await _notifier.exportImage();
    sw.stop();
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.benchmark,
      event: 'cache_save_2_ms',
      data: {'time_ms': sw.elapsedMilliseconds},
    );
    debugPrint('  CacheSave2: ${sw.elapsedMilliseconds}ms');

    // Undo
    _notifier.undo();
    await _waitForIdle();

    // Save after undo — should restore cached export
    sw = Stopwatch()..start();
    await _notifier.exportImage();
    sw.stop();
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.benchmark,
      event: 'cache_save_after_undo_ms',
      data: {'time_ms': sw.elapsedMilliseconds},
    );
    debugPrint('  CacheSaveAfterUndo: ${sw.elapsedMilliseconds}ms');

    // Redo
    _notifier.redo();
    await _waitForIdle();

    // Save after redo — should be cache hit
    sw = Stopwatch()..start();
    await _notifier.exportImage();
    sw.stop();
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.benchmark,
      event: 'cache_save_after_redo_ms',
      data: {'time_ms': sw.elapsedMilliseconds},
    );
    debugPrint('  CacheSaveAfterRedo: ${sw.elapsedMilliseconds}ms');
  }

  // ──────────────────────────────────────────────────
  // Resize Benchmark
  // ──────────────────────────────────────────────────

  Future<void> runResizeBenchmark() async {
    final scales = [75, 50, 25]; // percent

    for (final pct in scales) {
      final w = ((_state.originalWidth ?? 1000) * pct / 100).round();
      final h = ((_state.originalHeight ?? 1000) * pct / 100).round();

      final sw = Stopwatch()..start();
      await _notifier.addOperations([
        EditOperation.resize(width: w, height: h),
      ]);
      await _waitForIdle();
      sw.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'resize_${pct}pct_ms',
        data: {'time_ms': sw.elapsedMilliseconds},
      );
      debugPrint('  Resize $pct%: ${sw.elapsedMilliseconds}ms');
    }
  }
}
