class TelemetryConfig {
  static const String mode = String.fromEnvironment('TELEMETRY_MODE', defaultValue: 'run');
  
  static bool get showOverlay => mode == 'internal' || mode == 'profiling';
  static bool get enableJsonl => mode == 'profiling';
  static bool get enableRustTracing => mode == 'profiling';
  static bool get enableBenchmarkSink => mode == 'benchmark';
}
