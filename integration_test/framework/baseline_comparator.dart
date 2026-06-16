import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shrinky/core/telemetry/sinks/benchmark_sink.dart';

/// Defines thresholds for failing a benchmark.
class RegressionThresholds {
  final double maxLatencyIncreasePercent;
  final double maxMemoryIncreasePercent;

  const RegressionThresholds({
    this.maxLatencyIncreasePercent = 15.0,
    this.maxMemoryIncreasePercent = 20.0,
  });
}

class BaselineComparator {
  final String baselineFilePath;
  final RegressionThresholds thresholds;

  Map<String, dynamic> _baselineData = {};

  BaselineComparator({
    required this.baselineFilePath,
    this.thresholds = const RegressionThresholds(),
  });

  /// Loads baseline JSON. Returns true if loaded successfully.
  Future<bool> loadBaseline() async {
    final file = File(baselineFilePath);
    if (!await file.exists()) {
      debugPrint('No baseline found at $baselineFilePath');
      return false;
    }
    try {
      final contents = await file.readAsString();
      _baselineData = jsonDecode(contents) as Map<String, dynamic>;
      return true;
    } catch (e) {
      debugPrint('Failed to load baseline: $e');
      return false;
    }
  }

  /// Compares current summary against baseline.
  /// Throws an exception if regressions exceed thresholds.
  void compareAndValidate(MetricSummary current) {
    if (_baselineData.isEmpty || !_baselineData.containsKey(current.name)) {
      return; // No baseline for this metric
    }

    final baseline = _baselineData[current.name];
    final baselineP95 = (baseline['p95'] as num).toDouble();
    final currentP95 = current.p95.toDouble();

    // Check latency (lower is better)
    if (baselineP95 > 0) {
      final increasePercent = ((currentP95 - baselineP95) / baselineP95) * 100;
      if (increasePercent > thresholds.maxLatencyIncreasePercent) {
        throw Exception(
          'Regression detected in ${current.name}: '
          'P95 latency increased by ${increasePercent.toStringAsFixed(1)}% '
          '(${baselineP95.round()}ms -> ${currentP95.round()}ms)',
        );
      }
    }
  }

  /// Validates peak memory usage regression
  void compareMemoryAndValidate(int currentPeakMb) {
    if (_baselineData.isEmpty || !_baselineData.containsKey('global_peak_memory_mb')) {
      return;
    }

    final baselinePeak = (_baselineData['global_peak_memory_mb'] as num).toDouble();
    if (baselinePeak > 0) {
      final increasePercent = ((currentPeakMb - baselinePeak) / baselinePeak) * 100;
      if (increasePercent > thresholds.maxMemoryIncreasePercent) {
        throw Exception(
          'Memory regression detected: '
          'Peak memory increased by ${increasePercent.toStringAsFixed(1)}% '
          '(${baselinePeak.round()}MB -> $currentPeakMb MB)',
        );
      }
    }
  }
}
