import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/src/rust/frb_generated.dart';
import 'package:path_provider/path_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/routing/app_router.dart';
import 'core/error/error_logger.dart';
import 'core/telemetry/telemetry.dart';
import 'core/telemetry/telemetry_event.dart';
import 'core/telemetry/sinks/jsonl_disk_sink.dart';
import 'core/telemetry/sinks/overlay_sink.dart';
import 'core/telemetry/telemetry_config.dart';
import 'package:shrinky/src/rust/api/telemetry.dart';
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorLogger.setupErrorHandlers();
  await RustLib.init();

  // Initialize Unified Telemetry Platform
  
  if (TelemetryConfig.enableJsonl) {
    final appDir = await getApplicationDocumentsDirectory();
    final logsDir = '${appDir.path}/perf_logs';
    final diskSink = JsonlDiskSink();
    await diskSink.init(logsDir);
  }
  
  if (TelemetryConfig.showOverlay) {
    overlaySink.init();
  }
  
  if (TelemetryConfig.enableRustTracing) {
    initRustTelemetry();
  }
  
  if (TelemetryConfig.mode != 'run') {
    Telemetry.log(
      level: TelemetryLevel.info,
      category: TelemetryCategory.app,
      event: 'session_start',
      data: {'telemetry_mode': TelemetryConfig.mode},
    );
  }

  runApp(const ProviderScope(child: ShrinkyApp()));
}

class ShrinkyApp extends StatelessWidget {
  const ShrinkyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Shrinky',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
