import 'dart:async';
import 'dart:io';

/// Continuously samples RSS memory usage during tests.
class MemoryMonitor {
  Timer? _timer;
  int _peakMemoryMb = 0;
  final List<int> _samples = [];

  void start({Duration interval = const Duration(milliseconds: 100)}) {
    _peakMemoryMb = 0;
    _samples.clear();
    _timer?.cancel();
    
    _timer = Timer.periodic(interval, (_) {
      final currentMb = (ProcessInfo.currentRss / 1024 / 1024).round();
      _samples.add(currentMb);
      if (currentMb > _peakMemoryMb) {
        _peakMemoryMb = currentMb;
      }
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  int get currentMemoryMb => (ProcessInfo.currentRss / 1024 / 1024).round();
  int get peakMemoryMb => _peakMemoryMb;
  
  /// Returns the average memory usage over the monitored period.
  int get averageMemoryMb {
    if (_samples.isEmpty) return currentMemoryMb;
    final sum = _samples.fold<int>(0, (prev, element) => prev + element);
    return (sum / _samples.length).round();
  }

  void clear() {
    _peakMemoryMb = 0;
    _samples.clear();
  }
}
