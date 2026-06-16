import 'dart:async';
import 'dart:collection';
import '../telemetry.dart';
import '../telemetry_event.dart';

/// A Telemetry Sink that holds recent events in memory for a UI overlay.
/// It does NOT notify listeners on every event to prevent UI rebuild storms.
/// The overlay UI is expected to poll this sink (e.g., using a Timer or Ticker at 4Hz).
class OverlaySink {
  static const int maxStoredEvents = 1000;

  final Queue<TelemetryEvent> _recentEvents = Queue<TelemetryEvent>();
  StreamSubscription<TelemetryEvent>? _subscription;

  // Track some high-level aggregated metrics for the overlay
  int _totalEventsReceived = 0;
  int _lastMemoryMb = 0;
  int _lastExportTimeMs = 0;

  /// Initializes the sink and subscribes to the Telemetry Bus.
  void init() {
    _subscription = Telemetry.eventStream.listen(_onEvent);
  }

  void _onEvent(TelemetryEvent event) {
    _totalEventsReceived++;
    
    // Update aggregated state based on specific events
    if (event.category == TelemetryCategory.memory && event.event == 'memory_snapshot') {
      _lastMemoryMb = (event.data['rss_mb'] as num?)?.toInt() ?? _lastMemoryMb;
    } else if (event.category == TelemetryCategory.export && event.event == 'bg_export_completed') {
      _lastExportTimeMs = (event.data['time_ms'] as num?)?.toInt() ?? _lastExportTimeMs;
    }

    // Add to circular buffer
    _recentEvents.addLast(event);
    if (_recentEvents.length > maxStoredEvents) {
      _recentEvents.removeFirst();
    }
  }

  // ---- Polling API for the UI Overlay ----

  List<TelemetryEvent> get recentEvents => _recentEvents.toList(growable: false);
  int get totalEventsReceived => _totalEventsReceived;
  int get lastMemoryMb => _lastMemoryMb;
  int get lastExportTimeMs => _lastExportTimeMs;

  void dispose() {
    _subscription?.cancel();
    _recentEvents.clear();
  }
}

/// Global instance for the overlay UI to bind to.
final overlaySink = OverlaySink();
