import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shrinky/src/rust/frb_generated.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';

import 'package:shrinky/core/telemetry/sinks/benchmark_sink.dart';
import 'framework/run_benchmarks.dart';
import 'framework/report_generator.dart';

/// Consolidated benchmark test — runs on any connected device.
///
/// Usage:
///   flutter test integration_test/device_benchmark_test.dart -d [device_id]
///
/// This test requires a dataset to be pushed to the device via ADB:
///   adb push integration_test/assets/dataset/. /sdcard/Download/image_utility_benchmarks/
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Device Benchmark Suite', () {
    testWidgets('Core Pipeline + Stress Tests', (tester) async {
      // Show a visible UI so device screen isn't black
      runApp(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 24),
                  Text(
                    'Running Device Benchmarks...',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Please wait. Do not lock the screen.',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Initialize Rust FFI
      await RustLib.init();

      // ── Locate test images ──────────────────────────────
      List<String> testImagePaths = [];

      // ADB-pushed dataset
      final adbDataset = Directory('/sdcard/Download/image_utility_benchmarks');
      if (await adbDataset.exists()) {
        final images = adbDataset
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.jpg'))
            .toList();

        // Sort by path for consistent order
        images.sort((a, b) => a.path.compareTo(b.path));
        testImagePaths = images.map((f) => f.path).toList();
      }

      if (testImagePaths.isEmpty) {
        throw Exception(
          'No test images found. Please push dataset via ADB:\n'
          '  adb push integration_test/assets/dataset/. /sdcard/Download/image_utility_benchmarks/',
        );
      }

      debugPrint('Found ${testImagePaths.length} test images to benchmark.');

      // ── Determine output directory ─────────────────────
      String outputDir;
      final adbLogs = Directory('/sdcard/Download/image_utility_logs');
      if (await adbLogs.parent.exists()) {
        // We're on Android and can write to Download
        if (!await adbLogs.exists()) {
          await adbLogs.create(recursive: true);
        }
        outputDir = adbLogs.path;
      } else {
        final docsDir = await getApplicationDocumentsDirectory();
        outputDir = '${docsDir.path}/benchmark_results';
      }

      debugPrint('Output directory: $outputDir');

      // ── Run the full suite for each image ──────────────
      final List<MetricSummary> allSummaries = [];
      int maxPeakMemory = 0;
      int totalAvgMemory = 0;

      for (final testImagePath in testImagePaths) {
        debugPrint('\\n=== Running benchmarks for: $testImagePath ===');
        
        final imageName = testImagePath.split('/').last.replaceAll('.jpg', '');
        final imageOutputDir = '$outputDir/$imageName';
        final dir = Directory(imageOutputDir);
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }

        final result = await runBenchmarkSuite(
          testImagePath: testImagePath,
          outputDir: imageOutputDir,
          runStressTests: const bool.fromEnvironment('RUN_STRESS', defaultValue: true),
          runLongSession: const bool.fromEnvironment('RUN_SOAK', defaultValue: false),
        );

        allSummaries.addAll(result.summaries);
        if (result.peakMemoryMb > maxPeakMemory) {
          maxPeakMemory = result.peakMemoryMb;
        }
        totalAvgMemory += result.averageMemoryMb;
      }

      final combinedAvgMemory = testImagePaths.isNotEmpty 
          ? (totalAvgMemory / testImagePaths.length).round() 
          : 0;

      debugPrint('\\n=== Generating Combined Report ===');
      final combinedGenerator = ReportGenerator(outputDir: outputDir);
      await combinedGenerator.generateReports(
        suiteName: 'Core_Pipeline_Combined',
        summaries: allSummaries,
        peakMemoryMb: maxPeakMemory,
        averageMemoryMb: combinedAvgMemory,
      );
    });
  });
}
