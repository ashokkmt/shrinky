import 'dart:io';
import 'dart:typed_data';

import 'editor_state_models.dart';
import 'editor_telemetry.dart';

/// Holds the result of an image optimization operation.
///
/// Stores the encoded preview bytes, the resulting file size in KB,
/// and the path to the exported temp file on disk.
class CachedResult {
  /// Encoded image bytes (e.g. JPEG/PNG/WebP output).
  final Uint8List previewBytes;

  /// Resulting file size in kilobytes.
  final int sizeKb;

  /// Path to the temporary exported file on disk.
  final String exportFilePath;

  /// Timestamp of the most recent access — used for LRU eviction.
  DateTime lastAccessed;

  /// Number of times this entry has been retrieved from the cache.
  int accessCount;

  /// Optional metadata describing the export (used to restore footer state).
  final ExportMetadata? metadata;

  CachedResult({
    required this.previewBytes,
    required this.sizeKb,
    required this.exportFilePath,
    this.metadata,
    DateTime? lastAccessed,
    this.accessCount = 0,
  }) : lastAccessed = lastAccessed ?? DateTime.now();

  /// Approximate in-memory cost of this entry in bytes.
  int get memoryCost => previewBytes.length;
}

/// A global LRU cache for image optimization results.
///
/// Entries are keyed by a content-hash string. When the cache exceeds
/// [maxMemoryBytes] or [maxEntries], the least-recently-accessed entry
/// is evicted and its temp file is deleted from disk.
class OptimizationCache {
  /// Maximum total memory (in bytes) the cache may occupy.
  final int maxMemoryBytes;

  /// Maximum number of entries the cache may hold.
  final int maxEntries;

  /// Internal storage map: content-hash → cached result.
  final Map<String, CachedResult> _cache = {};

  /// Running total of memory consumed by all cached preview bytes.
  int _currentMemoryBytes = 0;

  OptimizationCache({
    this.maxMemoryBytes = 30 * 1024 * 1024, // 30 MB
    this.maxEntries = 10,
  });

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Returns the cached result for [hash], or `null` if not present.
  ///
  /// On a cache hit the entry's [CachedResult.lastAccessed] timestamp is
  /// refreshed and its [CachedResult.accessCount] is incremented.
  CachedResult? get(String hash) {
    final result = _cache[hash];
    if (result == null) return null;

    result.lastAccessed = DateTime.now();
    result.accessCount++;
    return result;
  }

  /// Stores [result] under the given content [hash].
  ///
  /// If the insertion would violate [maxMemoryBytes] or [maxEntries],
  /// the least-recently-accessed entries are evicted until there is room.
  void put(String hash, CachedResult result) {
    // If the key already exists, remove the old entry first so memory
    // accounting stays correct.
    if (_cache.containsKey(hash)) {
      _currentMemoryBytes -= _cache[hash]!.memoryCost;
      _cache.remove(hash);
    }

    // Evict until we have room for the new entry.
    while (_cache.length >= maxEntries ||
        _currentMemoryBytes + result.memoryCost > maxMemoryBytes) {
      if (_cache.isEmpty) break; // nothing left to evict
      _evictLRU();
    }

    _cache[hash] = result;
    _currentMemoryBytes += result.memoryCost;
  }

  /// Returns `true` if the cache contains an entry for [hash].
  bool containsKey(String hash) => _cache.containsKey(hash);

  /// Removes **all** entries and deletes every associated temp file from disk.
  void clear() {
    for (final entry in _cache.values) {
      _deleteTempFile(entry.exportFilePath);
    }
    _cache.clear();
    _currentMemoryBytes = 0;
  }

  // ---------------------------------------------------------------------------
  // Metrics getters
  // ---------------------------------------------------------------------------

  /// Number of entries currently in the cache.
  int get entryCount => _cache.length;

  /// Total memory used by cached preview bytes (in bytes).
  int get memoryUsageBytes => _currentMemoryBytes;

  /// Total memory used by cached preview bytes (in whole megabytes).
  int get memoryUsageMb => (_currentMemoryBytes / 1024 / 1024).round();

  /// Snapshot of all content-hash keys currently in the cache.
  List<String> get keys => _cache.keys.toList();

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  /// Evicts the least-recently-accessed entry from the cache.
  ///
  /// The entry's temp file is deleted from disk and [_currentMemoryBytes]
  /// is decremented accordingly.
  void _evictLRU() {
    if (_cache.isEmpty) return;

    String? oldestKey;
    DateTime? oldestTime;

    for (final entry in _cache.entries) {
      if (oldestTime == null || entry.value.lastAccessed.isBefore(oldestTime)) {
        oldestTime = entry.value.lastAccessed;
        oldestKey = entry.key;
      }
    }

    if (oldestKey != null) {
      final removed = _cache.remove(oldestKey);
      if (removed != null) {
        _currentMemoryBytes -= removed.memoryCost;
        _deleteTempFile(removed.exportFilePath);
        
        EditorTelemetry.instance.logCacheEviction(
          hash: oldestKey,
          cacheEntries: _cache.length,
          cacheMemoryMb: (_currentMemoryBytes / 1024 / 1024).round(),
        );
      }
    }
  }

  /// Attempts to delete the temp file at [path].
  ///
  /// Failures (e.g. file already deleted, permission error) are silently
  /// swallowed so cache operations never crash due to filesystem issues.
  void _deleteTempFile(String path) {
    try {
      final file = File(path);
      if (file.existsSync()) {
        file.deleteSync();
      }
    } catch (_) {
      // Intentionally swallowed — the file may already be gone or
      // the path may be invalid. Either way, cache bookkeeping is
      // more important than propagating a filesystem error.
    }
  }
}
