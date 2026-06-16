import 'dart:convert';
import 'package:uuid/uuid.dart';

enum TelemetryLevel {
  trace,
  debug,
  info,
  warn,
  error,
  fatal,
}

enum TelemetryCategory {
  app,
  image,
  export,
  cache,
  memory,
  ui,
  undo,
  benchmark,
  ffi,
  profile,
  telemetry,
}

/// The base class for all events on the Telemetry Bus.
class TelemetryEvent {
  static const int schemaVersion = 1;
  static final String sessionId = const Uuid().v4();

  final DateTime timestamp;
  final TelemetryLevel level;
  final TelemetryCategory category;
  final String event;
  final Map<String, dynamic> data;

  TelemetryEvent({
    required this.level,
    required this.category,
    required this.event,
    this.data = const {},
  }) : timestamp = DateTime.now();

  Map<String, dynamic> toJson() {
    return {
      'schema_version': schemaVersion,
      'session_id': sessionId,
      'ts': timestamp.toUtc().toIso8601String(),
      'level': level.name.toUpperCase(),
      'category': category.name.toUpperCase(),
      'event': event,
      ...data,
    };
  }

  String toJsonString() => jsonEncode(toJson());
}
