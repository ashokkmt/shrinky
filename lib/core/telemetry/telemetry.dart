import 'dart:async';
import 'telemetry_event.dart';

/// Central facade for the Unified Telemetry Platform.
/// Emits strongly-typed events to a broadcast stream.
class Telemetry {
  static final _eventBus = StreamController<TelemetryEvent>.broadcast();

  /// A stream of all telemetry events emitted by the application.
  /// Subsystems (Sinks) can listen to this stream.
  static Stream<TelemetryEvent> get eventStream => _eventBus.stream;

  /// Emits a new telemetry event to the bus.
  static void emit(TelemetryEvent event) {
    if (!_eventBus.isClosed) {
      _eventBus.add(event);
    }
  }

  /// Convenience method for emitting an event.
  static void log({
    required TelemetryLevel level,
    required TelemetryCategory category,
    required String event,
    Map<String, dynamic> data = const {},
  }) {
    emit(TelemetryEvent(
      level: level,
      category: category,
      event: event,
      data: data,
    ));
  }

  /// Specialized method for emitting a metric.
  static void metric({
    required TelemetryCategory category,
    required String event,
    required num value,
    Map<String, dynamic> data = const {},
  }) {
    emit(TelemetryEvent(
      level: TelemetryLevel.info,
      category: category,
      event: event,
      data: {'metric_value': value, ...data},
    ));
  }

  /// Close the event bus. Typically only needed during testing or app teardown.
  static void close() {
    _eventBus.close();
  }
}
