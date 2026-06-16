import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import 'package:shrinky/core/telemetry/sinks/benchmark_sink.dart';
import 'memory_monitor.dart';
import 'benchmark_runner.dart';
import 'stress_runner.dart';
import 'report_generator.dart';
import 'baseline_comparator.dart';

class BenchmarkSuiteResult {
  final List<MetricSummary> summaries;
  final int peakMemoryMb;
  final int averageMemoryMb;

  BenchmarkSuiteResult({
    required this.summaries,
    required this.peakMemoryMb,
    required this.averageMemoryMb,
  });
}

/// Runs the full benchmark suite against a single image.
///
/// [testImagePath]  — absolute path to the test image on the device.
/// [outputDir]      — directory to write JSON/CSV/MD reports.
/// [runStressTests] — if true, runs edit chain stress + undo/redo torture.
/// [runLongSession] — if true, runs a 5-minute soak test.
Future<BenchmarkSuiteResult> runBenchmarkSuite({
  required String testImagePath,
  required String outputDir,
  bool runStressTests = false,
  bool runLongSession = false,
}) async {
  final container = ProviderContainer();
  final benchmarkSink = BenchmarkSink();
  benchmarkSink.init();
  final memoryMonitor = MemoryMonitor();

  final benchmarkRunner = BenchmarkRunner(
    container: container,
    memoryMonitor: memoryMonitor,
  );

  debugPrint('Starting Benchmark Suite...');
  debugPrint('Image: $testImagePath');
  memoryMonitor.start();

  try {
    // ── Core Benchmarks ──────────────────────────────────

    debugPrint('\n── Image Load ──');
    await benchmarkRunner.runLoadBenchmark(testImagePath, iterations: 3);

    debugPrint('\n── Preview Generation ──');
    await benchmarkRunner.runPreviewBenchmark(iterations: 5);

    debugPrint('\n── Undo / Redo ──');
    await benchmarkRunner.runHistoryBenchmark(iterations: 10);

    debugPrint('\n── Export Generation ──');
    await benchmarkRunner.runExportBenchmark(iterations: 3);

    debugPrint('\n── Target Size ──');
    await benchmarkRunner.runTargetSizeBenchmark();

    debugPrint('\n── Resize ──');
    // Reload to start with fresh state for resize benchmark
    await benchmarkRunner.runLoadBenchmark(testImagePath, iterations: 1);
    await benchmarkRunner.runResizeBenchmark();

    debugPrint('\n── Export Cache Validation ──');
    // Reload fresh
    await benchmarkRunner.runLoadBenchmark(testImagePath, iterations: 1);
    await benchmarkRunner.runCacheValidation();

    // ── Stress Tests ─────────────────────────────────────

    if (runStressTests) {
      debugPrint('\n── Edit Chain Stress ──');
      await benchmarkRunner.runLoadBenchmark(testImagePath, iterations: 1);
      final stressRunner = StressRunner(
        container: container,
        memoryMonitor: memoryMonitor,
      );
      await stressRunner.runEditChainStress(numEdits: 25);

      debugPrint('\n── Undo/Redo Torture ──');
      await stressRunner.runUndoRedoTorture(cycles: 20);
    }

    if (runLongSession) {
      debugPrint('\n── Long Session Soak Test ──');
      final stressRunner = StressRunner(
        container: container,
        memoryMonitor: memoryMonitor,
      );
      await stressRunner.runLongSessionTest(
        testImagePath,
        duration: const Duration(minutes: 5),
      );
    }

  } catch (e, stack) {
    debugPrint('Benchmark suite error: $e\n$stack');
  } finally {
    memoryMonitor.stop();
  }

  // ── Report ───────────────────────────────────────────

  final summaries = benchmarkSink.getSummaries();
  await benchmarkSink.dispose();

  // Baseline Comparison
  final comparator = BaselineComparator(
    baselineFilePath: '$outputDir/Core_Pipeline_latest.json',
  );
  final hasBaseline = await comparator.loadBaseline();

  if (hasBaseline) {
    debugPrint('\nComparing against baseline...');
    try {
      comparator.compareMemoryAndValidate(memoryMonitor.peakMemoryMb);
      for (final s in summaries) {
        comparator.compareAndValidate(s);
      }
      debugPrint('✅ All metrics within acceptable regression thresholds.');
    } catch (e) {
      debugPrint('⚠️  REGRESSION: $e');
    }
  } else {
    debugPrint('No baseline found. This run establishes the baseline.');
  }

  // Report Generation
  final generator = ReportGenerator(outputDir: outputDir);
  await generator.generateReports(
    suiteName: 'Core_Pipeline',
    summaries: summaries,
    peakMemoryMb: memoryMonitor.peakMemoryMb,
    averageMemoryMb: memoryMonitor.averageMemoryMb,
  );

  debugPrint('\n✅ Benchmark complete. Reports saved to $outputDir.');

  return BenchmarkSuiteResult(
    summaries: summaries,
    peakMemoryMb: memoryMonitor.peakMemoryMb,
    averageMemoryMb: memoryMonitor.averageMemoryMb,
  );
}
