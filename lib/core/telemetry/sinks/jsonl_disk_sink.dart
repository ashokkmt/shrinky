import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../telemetry.dart';
import '../telemetry_event.dart';

/// A Telemetry Sink that writes events to a structured JSONL file on disk.
/// Intended to be pulled via `adb pull` for offline analysis.
class JsonlDiskSink {
  IOSink? _sink;
  String? _currentLogFile;
  StreamSubscription<TelemetryEvent>? _subscription;

  /// Initializes the disk sink and subscribes to the Telemetry Bus.
  Future<void> init(String projectLogsDir) async {
    if (kReleaseMode) {
      // In strict production, disk logging is usually disabled unless requested.
      // We rely on the tree shaking, but this is a secondary safeguard.
      return;
    }

    try {
      final dir = Directory(projectLogsDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      await _cleanupOldLogs(dir);

      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
      _currentLogFile = '$projectLogsDir/telemetry_$timestamp.jsonl';
      final file = File(_currentLogFile!);
      _sink = file.openWrite(mode: FileMode.append);

      // Subscribe to the unified telemetry bus
      _subscription = Telemetry.eventStream.listen(_onEvent);
    } catch (e) {
      debugPrint('JsonlDiskSink init failed: $e');
    }
  }

  void _onEvent(TelemetryEvent event) {
    if (_sink == null) return;
    try {
      _sink!.writeln(event.toJsonString());
    } catch (_) {
      // Silently fail to never crash the app due to logging
    }
  }

  /// Keep only the last 10 session logs to prevent disk bloat.
  Future<void> _cleanupOldLogs(Directory dir) async {
    try {
      final files = await dir.list().where((e) => e is File && e.path.endsWith('.jsonl')).toList();
      if (files.length > 10) {
        files.sort((a, b) => a.statSync().modified.compareTo(b.statSync().modified));
        for (var i = 0; i < files.length - 10; i++) {
          await files[i].delete();
        }
      }
    } catch (_) {
      // Ignore cleanup failures
    }
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    await _sink?.flush();
    await _sink?.close();
    _sink = null;
  }
}
