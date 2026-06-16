# Shrinky — Testing & Benchmarking Guide

## Overview

This project uses a production-grade ADB-powered benchmarking and stress-testing
framework designed specifically for the image editor's pipeline. It measures
real-world performance on physical Android devices, tracks regressions, and
validates cache, history, and memory behavior.

---

## Project Test Structure

```
integration_test/
├── device_benchmark_test.dart     ← Single entry point for ALL benchmarks
├── framework/
│   ├── benchmark_runner.dart      ← Core benchmark scenarios
│   ├── stress_runner.dart         ← Stress & soak tests
│   ├── metrics_collector.dart     ← Statistical aggregation (P50/P95/P99)
│   ├── memory_monitor.dart        ← RSS memory tracking
│   ├── baseline_comparator.dart   ← Regression detection (15% latency / 20% memory)
│   ├── report_generator.dart      ← JSON/CSV/Markdown report output
│   └── run_benchmarks.dart        ← Suite orchestrator
├── assets/
│   └── dataset/                   ← Generated test images (1MP–64MP)
test_driver/
└── integration_test.dart          ← Flutter integration test driver
scripts/
├── adb_benchmark_runner.dart      ← Full ADB automation (detect → build → run → report)
├── generate_dataset.dart          ← Synthesize JPEG/PNG test images
└── pull_logs.sh                   ← Pull runtime perf logs from device
```

---

## Quick Start

### Prerequisites

- Android device connected via USB with **USB debugging** enabled
- `adb devices` shows the device
- Flutter SDK installed with Android toolchain

### Verify device connection

```bash
adb devices
```

---

## Running Tests

### Option 1: Full Automated Pipeline (Recommended)

Runs everything end-to-end: generates dataset, builds APK, pushes to device,
runs benchmarks, pulls results, generates report.

```bash
dart run scripts/adb_benchmark_runner.dart
```

**Flags:**
- `--skip-build` — Skip dataset generation, APK build, and push (use when re-running)
- `--stress` — Include edit chain stress + undo/redo torture tests
- `--soak` — Include 5-minute long session soak test

```bash
# Re-run without rebuilding (fast iteration)
dart run scripts/adb_benchmark_runner.dart --skip-build

# Full stress test run
dart run scripts/adb_benchmark_runner.dart --stress --soak
```

### Option 2: Direct Flutter Test (Manual)

Run the benchmark test directly on a connected device:

```bash
flutter test integration_test/device_benchmark_test.dart -d <device_id>
```

Example:
```bash
flutter test integration_test/device_benchmark_test.dart -d RZCXA0VB7TR
```

### Option 3: Generate Dataset Only

Create synthetic test images without running benchmarks:

```bash
dart run scripts/generate_dataset.dart
```

This generates images in `integration_test/assets/dataset/`:
- 1MP, 5MP, 12MP, 24MP, 48MP, 64MP JPEGs (low-detail + high-detail)
- 12MP transparent PNG

### Option 4: Pull Runtime Logs Only

Pull performance logs from a previous app session:

```bash
bash scripts/pull_logs.sh
```

---

## What Gets Tested

### Core Benchmarks (always run)

| Benchmark | What It Measures | Iterations |
|---|---|---|
| **Image Load** | File read + decode + FFI init + preview generation | 3 |
| **Preview Generation** | Rotate, flip, crop operations → preview pipeline | 5 |
| **Undo / Redo** | History navigation latency | 10 |
| **Export Generation** | Full-resolution encode at different quality levels | 3 |
| **Target Size** | Binary search compression (200KB, 500KB, 1MB) | 3 |
| **Resize** | Downscale to 75%, 50%, 25% | 3 |
| **Cache Validation** | Save→Save→Undo→Save→Redo→Save (cache hit verification) | 1 |

### Stress Tests (with `--stress`)

| Test | What It Validates |
|---|---|
| **Edit Chain Stress** | 25 rapid edits (rotate/flip/crop), tracks latency scaling + memory growth |
| **Undo/Redo Torture** | 20 cycles of mixed undo-3/redo-3 sequences, validates history integrity |

### Long Session Test (with `--soak`)

| Test | What It Validates |
|---|---|
| **5-Minute Soak** | Continuous edits + undo/redo + periodic exports. Detects memory leaks and performance degradation over time |

---

## Output Reports

Reports are generated in three formats:

| Format | Purpose | Location |
|---|---|---|
| JSON | Machine-readable, used for baseline comparison | `logs/adb_benchmarks/Core_Pipeline_<timestamp>.json` |
| CSV | Spreadsheet analysis | `logs/adb_benchmarks/Core_Pipeline_<timestamp>.csv` |
| Markdown | Human-readable report with tables | `logs/adb_benchmarks/Core_Pipeline_<timestamp>.md` |
| Device Report | Combined report with device specs + thermal data | `logs/adb_benchmarks/Device_Benchmark_Report.md` |

### Example JSON output

```json
{
  "global_peak_memory_mb": 484,
  "global_average_memory_mb": 390,
  "image_load_total_ms": {
    "count": 3,
    "min": 14438,
    "avg": 15026,
    "median": 14771,
    "p95": 16200,
    "max": 16870
  },
  "undo_latency_ms": {
    "count": 10,
    "avg": 1.6,
    "p95": 8,
    "max": 14
  }
}
```

---

## Regression Detection

The framework automatically compares new results against the stored baseline
(`Core_Pipeline_latest.json`). It fails if:

| Metric | Threshold |
|---|---|
| P95 Latency increase | **> 15%** |
| Peak Memory increase | **> 20%** |

The first run establishes the baseline. Subsequent runs compare against it.

To reset the baseline, delete `Core_Pipeline_latest.json` from the output directory.

---

## Thermal Monitoring

When using the ADB orchestrator, battery temperature is polled every 15 seconds
via `adb shell dumpsys battery`. Results are included in the Device Benchmark
Report to identify thermal throttling during sustained workloads.

---

## Runtime Performance Logs

The app itself logs granular performance data during normal usage. These logs
are written to the device in JSONL format and can be pulled via:

```bash
bash scripts/pull_logs.sh
```

Each session log contains timestamped entries for:
- Image load breakdown (file read, decode, EXIF, init)
- Preview pipeline breakdown (crop, resize, rotate, flip, encode times)
- Export pipeline breakdown (same + target size iterations)
- Optimization events (time, reason, hash, result size, cache stats)
- Cache hits/misses with reasons
- Undo/redo with latency
- Save/share with latency
- Memory snapshots
- Tool switches

---

## Troubleshooting

### "No test image found"

Push the dataset to the device first:
```bash
dart run scripts/generate_dataset.dart
adb push integration_test/assets/dataset/. /sdcard/Download/image_utility_benchmarks/
```

### "Permission denied" on Android 11+

The orchestrator grants permissions automatically. If running manually:
```bash
adb shell appops set com.shrinky.app MANAGE_EXTERNAL_STORAGE allow
```

### Black screen during test

This is normal for integration tests. The test displays a "Running Benchmarks"
message. The actual image processing happens in the Rust FFI backend.

### 64MP images cause OOM

Expected behavior on devices with < 12GB RAM. The 64MP high-detail test image
requires ~1.5GB of working memory. Use 12MP or 24MP images for regular testing.

### Test times out

The default Flutter integration test timeout is 10 minutes. For stress tests
with large images, the test may exceed this. The orchestrator handles this
gracefully and still pulls whatever results were generated.
