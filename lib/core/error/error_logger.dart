import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';

class ErrorLogger {
  static void logError(Object error, StackTrace? stackTrace) {
    if (kDebugMode) {
      developer.log('Error: $error', error: error, stackTrace: stackTrace);
    }
    // Local logging only, no crash reporting SDK per requirements
  }
  
  static void setupErrorHandlers() {
    FlutterError.onError = (details) {
      logError(details.exception, details.stack);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      logError(error, stack);
      return true;
    };
  }
}
