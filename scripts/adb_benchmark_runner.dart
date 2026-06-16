import 'dart:io';
import 'dart:convert';
import 'dart:async';

/// ADB-Powered Device Benchmark Orchestrator
///
/// Usage: dart run scripts/adb_benchmark_runner.dart [--stress] [--soak]
///
/// This script:
///   1. Detects an attached Android device via ADB
///   2. Extracts device metadata (model, RAM, Android version)
///   3. Generates and pushes the test dataset to the device
///   4. Builds and installs the debug APK
///   5. Grants storage permissions automatically
///   6. Monitors battery temperature during the run
///   7. Runs the benchmark suite natively on the device
///   8. Pulls results and generates a combined report
Future<void> main(List<String> args) async {
  final runStress = args.contains('--stress');
  final runSoak = args.contains('--soak');
  final skipBuild = args.contains('--skip-build');

  print('═══════════════════════════════════════════════════════');
  print('  ADB Device Benchmark & Stress Testing Framework');
  print('═══════════════════════════════════════════════════════');

  // ── 1. Detect Device ─────────────────────────────────
  final deviceId = await _detectDevice();
  if (deviceId == null) {
    print('ERROR: No Android device found.');
    print('Connect a device with USB debugging enabled and try again.');
    exit(1);
  }
  print('✓ Device: $deviceId');

  // ── 2. Extract Device Metadata ───────────────────────
  final metadata = await _extractDeviceMetadata(deviceId);
  print('  Model:   ${metadata['model']}');
  print('  Android: ${metadata['android_version']}');
  print('  CPU:     ${metadata['cpu_arch']}');
  print('  RAM:     ${metadata['total_ram']}');
  print('');

  if (!skipBuild) {
    // ── 3. Generate Dataset ──────────────────────────────
    print('Generating test dataset...');
    await _runCommand('dart', ['run', 'scripts/generate_dataset.dart']);

    // ── 4. Push Dataset to Device ────────────────────────
    final remoteDatasetDir = '/sdcard/Download/image_utility_benchmarks';
    print('Clearing old dataset on device...');
    await _runCommand('adb', ['-s', deviceId, 'shell', 'rm', '-rf', remoteDatasetDir]);
    print('Pushing dataset to device...');
    await _runCommand('adb', ['-s', deviceId, 'shell', 'mkdir', '-p', remoteDatasetDir]);
    await _runCommand('adb', ['-s', deviceId, 'push', 'integration_test/assets/dataset/.', remoteDatasetDir]);

    // ── 5. Build & Install APK ───────────────────────────
    print('Building debug APK...');
    await _runCommand('flutter', ['build', 'apk', '--debug']);
    print('Installing APK...');
    await _runCommand('adb', ['-s', deviceId, 'install', '-r', 'build/app/outputs/flutter-apk/app-debug.apk']);
  }

  // ── 6. Grant Permissions ─────────────────────────────
  print('Granting storage permissions...');
  await _runCommand('adb', ['-s', deviceId, 'shell', 'appops', 'set', 'com.shrinky.app', 'MANAGE_EXTERNAL_STORAGE', 'allow']);
  // Ignore errors from pm grant — some Android versions don't support it
  await Process.run('adb', ['-s', deviceId, 'shell', 'pm', 'grant', 'com.shrinky.app', 'android.permission.READ_EXTERNAL_STORAGE']);
  await Process.run('adb', ['-s', deviceId, 'shell', 'pm', 'grant', 'com.shrinky.app', 'android.permission.WRITE_EXTERNAL_STORAGE']);

  // ── 7. Start Thermal Polling ─────────────────────────
  print('Starting thermal monitor...');
  final thermalLogs = <Map<String, dynamic>>[];
  final thermalTimer = Timer.periodic(const Duration(seconds: 15), (timer) async {
    try {
      final battery = await _runCommandOutput('adb', ['-s', deviceId, 'shell', 'dumpsys', 'battery']);
      for (var line in battery.split('\n')) {
        if (line.contains('temperature:')) {
          final val = int.tryParse(line.split(':').last.trim());
          if (val != null) {
            thermalLogs.add({
              'time': DateTime.now().toIso8601String(),
              'temperature_c': val ~/ 10,
            });
          }
        }
      }
    } catch (_) {}
  });

  // ── 8. Run Tests on Device ───────────────────────────
  print('');
  print('Running benchmark suite on device...');
  print('─────────────────────────────────────────────────────');
  final testProcess = await Process.start(
    'flutter',
    [
      'test',
      'integration_test/device_benchmark_test.dart',
      '-d',
      deviceId,
      '--dart-define=RUN_STRESS=$runStress',
      '--dart-define=RUN_SOAK=$runSoak',
      '--dart-define=TELEMETRY_MODE=benchmark',
    ],
  );

  testProcess.stdout.transform(utf8.decoder).listen((data) => stdout.write(data));
  testProcess.stderr.transform(utf8.decoder).listen((data) => stderr.write(data));

  final exitCode = await testProcess.exitCode;
  thermalTimer.cancel();

  print('─────────────────────────────────────────────────────');
  if (exitCode == 0) {
    print('✅ Tests passed.');
  } else {
    print('⚠️  Tests exited with code $exitCode');
  }

  // ── 9. Pull Logs ─────────────────────────────────────
  final localLogsDir = 'logs/adb_benchmarks';
  final localDir = Directory(localLogsDir);
  if (!await localDir.exists()) await localDir.create(recursive: true);

  print('Pulling benchmark results from device...');
  await Process.run('adb', ['-s', deviceId, 'pull', '/sdcard/Download/image_utility_logs/.', localLogsDir]);

  // ── 10. Generate Combined Report ─────────────────────
  await _generateFinalReport(metadata, thermalLogs, localLogsDir);

  print('═══════════════════════════════════════════════════════');
  print('  Done. Report at: $localLogsDir/Device_Benchmark_Report.md');
  print('═══════════════════════════════════════════════════════');
}

// ─────────────────────────────────────────────────────────────
// Helpers
// ─────────────────────────────────────────────────────────────

Future<String?> _detectDevice() async {
  final out = await _runCommandOutput('adb', ['devices']);
  for (var line in out.split('\n').skip(1)) {
    final trimmed = line.trim();
    if (trimmed.isNotEmpty && trimmed.endsWith('device')) {
      return trimmed.split(RegExp(r'\s+')).first;
    }
  }
  return null;
}

Future<Map<String, String>> _extractDeviceMetadata(String deviceId) async {
  final model = (await _runCommandOutput('adb', ['-s', deviceId, 'shell', 'getprop', 'ro.product.model'])).trim();
  final androidVersion = (await _runCommandOutput('adb', ['-s', deviceId, 'shell', 'getprop', 'ro.build.version.release'])).trim();
  final cpuArch = (await _runCommandOutput('adb', ['-s', deviceId, 'shell', 'getprop', 'ro.product.cpu.abi'])).trim();

  final meminfo = await _runCommandOutput('adb', ['-s', deviceId, 'shell', 'cat', '/proc/meminfo']);
  String totalRam = 'Unknown';
  for (var line in meminfo.split('\n')) {
    if (line.startsWith('MemTotal:')) {
      totalRam = line.replaceAll('MemTotal:', '').trim();
      break;
    }
  }

  return {
    'model': model,
    'android_version': androidVersion,
    'cpu_arch': cpuArch,
    'total_ram': totalRam,
  };
}

Future<void> _runCommand(String exe, List<String> args) async {
  final process = await Process.start(exe, args);
  process.stdout.transform(utf8.decoder).listen((data) => stdout.write(data));
  process.stderr.transform(utf8.decoder).listen((data) => stderr.write(data));
  final code = await process.exitCode;
  if (code != 0) {
    print('WARNING: $exe ${args.join(' ')} exited with code $code');
  }
}

Future<String> _runCommandOutput(String exe, List<String> args) async {
  final res = await Process.run(exe, args);
  return res.stdout.toString();
}

Future<void> _generateFinalReport(
  Map<String, String> metadata,
  List<Map<String, dynamic>> thermalLogs,
  String logsDir,
) async {
  final reportFile = File('$logsDir/Device_Benchmark_Report.md');

  final sb = StringBuffer();
  sb.writeln('# Device Benchmark Report');
  sb.writeln('Generated: ${DateTime.now().toIso8601String()}\n');

  sb.writeln('## Device Specifications');
  sb.writeln('| Property | Value |');
  sb.writeln('|---|---|');
  sb.writeln('| Model | ${metadata['model']} |');
  sb.writeln('| Android Version | ${metadata['android_version']} |');
  sb.writeln('| CPU Architecture | ${metadata['cpu_arch']} |');
  sb.writeln('| Total RAM | ${metadata['total_ram']} |');
  sb.writeln('');

  if (thermalLogs.isNotEmpty) {
    sb.writeln('## Thermal Monitoring');
    sb.writeln('| Time | Battery Temp (°C) |');
    sb.writeln('|---|---|');
    for (var log in thermalLogs) {
      sb.writeln('| ${log['time']} | ${log['temperature_c']} |');
    }
    sb.writeln('');
  }

  sb.writeln('## Benchmark Results\n');

  final dir = Directory(logsDir);
  if (await dir.exists()) {
    final jsonFiles = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json'));
    for (var file in jsonFiles) {
      sb.writeln('### ${file.path.split('/').last}');
      sb.writeln('```json');
      sb.writeln(file.readAsStringSync());
      sb.writeln('```\n');
    }

    final mdFiles = dir.listSync().whereType<File>().where(
      (f) => f.path.endsWith('.md') && !f.path.contains('Device_Benchmark_Report'),
    );
    for (var file in mdFiles) {
      sb.writeln('---');
      sb.writeln(file.readAsStringSync());
    }
  }

  await reportFile.writeAsString(sb.toString());
}
