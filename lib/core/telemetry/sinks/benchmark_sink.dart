import 'dart:async';
import '../telemetry.dart';
import '../telemetry_event.dart';

class MetricSummary {
  final String name;
  final int count;
  final num min;
  final num max;
  final num avg;
  final num median;
  final num p95;
  final num p99;

  const MetricSummary({
    required this.name,
    required this.count,
    required this.min,
    required this.max,
    required this.avg,
    required this.median,
    required this.p95,
    required this.p99,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'count': count,
        'min': min,
        'max': max,
        'avg': avg,
        'median': median,
        'p95': p95,
        'p99': p99,
      };

  factory MetricSummary.fromJson(Map<String, dynamic> json) {
    return MetricSummary(
      name: json['name'] as String,
      count: json['count'] as int,
      min: json['min'] as num,
      max: json['max'] as num,
      avg: json['avg'] as num,
      median: json['median'] as num,
      p95: json['p95'] as num,
      p99: json['p99'] as num,
    );
  }
}

/// A Telemetry Sink specifically for Benchmark runs.
/// It listens for events and computes aggregate stats.
class BenchmarkSink {
  StreamSubscription<TelemetryEvent>? _subscription;
  final Map<String, List<num>> _metrics = {};

  void init() {
    _subscription = Telemetry.eventStream.listen(_onEvent);
  }

  void _onEvent(TelemetryEvent event) {
    if (event.category == TelemetryCategory.profile || event.category == TelemetryCategory.benchmark) {
      if (event.data.containsKey('time_ms')) {
        final val = event.data['time_ms'] as num;
        _metrics.putIfAbsent(event.event, () => []).add(val);
      } else if (event.data.containsKey('duration_ms')) {
        final val = event.data['duration_ms'] as num;
        _metrics.putIfAbsent(event.event, () => []).add(val);
      } else if (event.data.containsKey('metric_value')) {
        final val = event.data['metric_value'] as num;
        _metrics.putIfAbsent(event.event, () => []).add(val);
      } else if (event.data.containsKey('memory_mb')) {
        final val = event.data['memory_mb'] as num;
        _metrics.putIfAbsent(event.event, () => []).add(val);
      }
    }
  }

  List<MetricSummary> getSummaries() {
    final summaries = <MetricSummary>[];
    for (final entry in _metrics.entries) {
      final values = entry.value..sort();
      if (values.isEmpty) continue;

      final min = values.first;
      final max = values.last;
      final avg = values.fold<num>(0, (a, b) => a + b) / values.length;

      num percentile(int p) {
        if (values.length == 1) return values.first;
        final idx = (p / 100.0) * (values.length - 1);
        final lower = idx.floor();
        final upper = idx.ceil();
        final weight = idx - lower;
        return values[lower] * (1 - weight) + values[upper] * weight;
      }

      summaries.add(MetricSummary(
        name: entry.key,
        count: values.length,
        min: min,
        max: max,
        avg: avg,
        median: percentile(50),
        p95: percentile(95),
        p99: percentile(99),
      ));
    }
    return summaries;
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _metrics.clear();
  }
}
