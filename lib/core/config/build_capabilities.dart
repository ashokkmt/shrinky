import 'package:flutter/foundation.dart';

class BuildCapabilities {
  /// Experimental codecs (PNG, WebP, AVIF) are hidden in release builds to 
  /// protect production users from unstable/unoptimized workflows.
  static bool get supportsExperimentalCodecs => !kReleaseMode;
}
