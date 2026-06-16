import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/src/rust/api/editor.dart';
import 'package:shrinky/core/telemetry/telemetry.dart';
import 'package:shrinky/core/telemetry/telemetry_event.dart';

import 'memory_monitor.dart';

class StressRunner {
  final ProviderContainer container;
  final MemoryMonitor memoryMonitor;

  StressRunner({
    required this.container,
    required this.memoryMonitor,
  });

  EditorNotifier get _notifier => container.read(editorProvider.notifier);
  EditorState get _state => container.read(editorProvider);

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
  // Edit Chain Stress Test
  // ──────────────────────────────────────────────────

  Future<void> runEditChainStress({int numEdits = 25}) async {
    debugPrint('  Running edit chain stress ($numEdits edits)...');
    final startMemory = memoryMonitor.currentMemoryMb;

    for (int i = 0; i < numEdits; i++) {
      final sw = Stopwatch()..start();

      if (i % 5 == 0) {
        await _notifier.addOperations([EditOperation.rotate(degrees: 90)]);
      } else if (i % 5 == 1) {
        await _notifier.addOperations([EditOperation.flip(horizontal: true, vertical: false)]);
      } else if (i % 5 == 2) {
        await _notifier.addOperations([EditOperation.crop(x: 10, y: 10, width: 2000, height: 1500)]);
      } else if (i % 5 == 3) {
        await _notifier.addOperations([EditOperation.flip(horizontal: false, vertical: true)]);
      } else {
        await _notifier.addOperations([EditOperation.rotate(degrees: 270)]);
      }

      await _waitForIdle();
      sw.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'stress_edit_latency_ms',
        data: {'time_ms': sw.elapsedMilliseconds},
      );

      if (i % 10 == 0) {
        debugPrint('    Edit $i/$numEdits: ${sw.elapsedMilliseconds}ms, mem=${memoryMonitor.currentMemoryMb}MB');
      }
    }

    final endMemory = memoryMonitor.currentMemoryMb;
    final memoryGrowth = endMemory - startMemory;
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.benchmark,
      event: 'stress_memory_growth_mb',
      data: {'memory_mb': memoryGrowth},
    );
    debugPrint('  Edit chain done. Memory growth: ${memoryGrowth}MB');
  }

  // ──────────────────────────────────────────────────
  // Undo/Redo Torture Test
  // ──────────────────────────────────────────────────

  Future<void> runUndoRedoTorture({int cycles = 20}) async {
    debugPrint('  Running undo/redo torture ($cycles cycles)...');

    // First build up some history
    for (int i = 0; i < 5; i++) {
      await _notifier.addOperations([EditOperation.rotate(degrees: 90)]);
      await _waitForIdle();
    }

    // Now do rapid undo/redo cycles
    for (int i = 0; i < cycles; i++) {
      // Undo 3
      for (int u = 0; u < 3; u++) {
        final sw = Stopwatch()..start();
        _notifier.undo();
        await _waitForIdle();
        sw.stop();
        Telemetry.log(
          level: TelemetryLevel.info,
          category: TelemetryCategory.benchmark,
          event: 'torture_undo_ms',
          data: {'time_ms': sw.elapsedMilliseconds},
        );
      }

      // Redo 2
      for (int r = 0; r < 2; r++) {
        final sw = Stopwatch()..start();
        _notifier.redo();
        await _waitForIdle();
        sw.stop();
        Telemetry.log(
          level: TelemetryLevel.info,
          category: TelemetryCategory.benchmark,
          event: 'torture_redo_ms',
          data: {'time_ms': sw.elapsedMilliseconds},
        );
      }

      // Redo 1 more
      final sw = Stopwatch()..start();
      _notifier.redo();
      await _waitForIdle();
      sw.stop();
      Telemetry.log(
        level: TelemetryLevel.info,
        category: TelemetryCategory.benchmark,
        event: 'torture_redo_ms',
        data: {'time_ms': sw.elapsedMilliseconds},
      );
    }

    debugPrint('  Undo/redo torture done.');
  }

  // ──────────────────────────────────────────────────
  // Long Session / Soak Test
  // ──────────────────────────────────────────────────

  Future<void> runLongSessionTest(
    String imagePath, {
    Duration duration = const Duration(minutes: 5),
  }) async {
    debugPrint('  Running long session test (${duration.inMinutes}m)...');
    final endTime = DateTime.now().add(duration);
    final startMemory = memoryMonitor.currentMemoryMb;
    int iterations = 0;

    while (DateTime.now().isBefore(endTime)) {
      // Reload every 15 iterations to simulate opening new images
      if (iterations > 0 && iterations % 15 == 0) {
        final size = 0; // Test mock size
        await _notifier.loadImage(imagePath, size);
        await _waitForIdle();
      }

      // Apply an edit
      await _notifier.addOperations([EditOperation.flip(horizontal: true, vertical: false)]);
      await _waitForIdle();

      // Undo
      _notifier.undo();
      await _waitForIdle();

      // Redo
      _notifier.redo();
      await _waitForIdle();

      // Periodically export
      if (iterations % 5 == 0) {
        await _notifier.exportImage();
      }

      iterations++;

      if (iterations % 20 == 0) {
        final currentMem = memoryMonitor.currentMemoryMb;
        debugPrint('    Session iter $iterations: mem=${currentMem}MB');
        Telemetry.log(
          level: TelemetryLevel.info,
          category: TelemetryCategory.benchmark,
          event: 'session_memory_mb',
          data: {'memory_mb': currentMem},
        );
      }
    }

    final endMemory = memoryMonitor.currentMemoryMb;
    final memoryGrowth = endMemory - startMemory;
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.benchmark,
      event: 'session_memory_growth_mb',
      data: {'memory_mb': memoryGrowth},
    );
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.benchmark,
      event: 'session_iterations',
      data: {'metric_value': iterations},
    );
    debugPrint('  Long session done. $iterations iterations, memory growth: ${memoryGrowth}MB');
  }
}
