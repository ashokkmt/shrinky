import 'dart:convert';
import 'dart:io';
import 'package:shrinky/core/telemetry/sinks/benchmark_sink.dart';

class ReportGenerator {
  final String outputDir;

  ReportGenerator({required this.outputDir});

  Future<void> generateReports({
    required String suiteName,
    required List<MetricSummary> summaries,
    required int peakMemoryMb,
    required int averageMemoryMb,
  }) async {
    final dir = Directory(outputDir);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final baseName = '$outputDir/${suiteName}_$timestamp';

    await _writeJson('$baseName.json', summaries, peakMemoryMb, averageMemoryMb);
    await _writeCsv('$baseName.csv', summaries);
    await _writeMarkdown('$baseName.md', suiteName, summaries, peakMemoryMb, averageMemoryMb);
    
    // Also save a 'latest' copy for baseline comparison
    await _writeJson('$outputDir/${suiteName}_latest.json', summaries, peakMemoryMb, averageMemoryMb);
  }

  Future<void> _writeJson(String path, List<MetricSummary> summaries, int peakMb, int avgMb) async {
    final map = <String, dynamic>{
      'global_peak_memory_mb': peakMb,
      'global_average_memory_mb': avgMb,
      'timestamp': DateTime.now().toIso8601String(),
    };
    
    for (final summary in summaries) {
      map[summary.name] = summary.toJson();
    }
    
    await File(path).writeAsString(const JsonEncoder.withIndent('  ').convert(map));
  }

  Future<void> _writeCsv(String path, List<MetricSummary> summaries) async {
    final buffer = StringBuffer();
    buffer.writeln('Metric,Count,Min(ms),Max(ms),Avg(ms),Median(ms),P95(ms),P99(ms)');
    
    for (final s in summaries) {
      buffer.writeln('${s.name},${s.count},${s.min.round()},${s.max.round()},${s.avg.round()},${s.median.round()},${s.p95.round()},${s.p99.round()}');
    }
    
    await File(path).writeAsString(buffer.toString());
  }

  Future<void> _writeMarkdown(String path, String suiteName, List<MetricSummary> summaries, int peakMb, int avgMb) async {
    final buffer = StringBuffer();
    buffer.writeln('# Benchmark Report: $suiteName');
    buffer.writeln('Date: ${DateTime.now().toIso8601String()}\n');
    
    buffer.writeln('## Memory Usage');
    buffer.writeln('- **Peak Memory:** $peakMb MB');
    buffer.writeln('- **Average Memory:** $avgMb MB\n');
    
    buffer.writeln('## Latency Metrics (ms)');
    buffer.writeln('| Metric | Count | Min | Avg | Median | P95 | P99 | Max |');
    buffer.writeln('|--------|-------|-----|-----|--------|-----|-----|-----|');
    
    for (final s in summaries) {
      buffer.writeln('| ${s.name} | ${s.count} | ${s.min.round()} | ${s.avg.round()} | ${s.median.round()} | **${s.p95.round()}** | ${s.p99.round()} | ${s.max.round()} |');
    }
    
    await File(path).writeAsString(buffer.toString());
  }
}
