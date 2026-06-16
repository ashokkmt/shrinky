#!/bin/bash
# Pull performance logs from Android device to project's logs/ directory.
# Usage: ./scripts/pull_logs.sh
#
# Logs are stored on the device at:
#   /data/data/<app-package>/app_flutter/perf_logs/
# (or via adb: the app's documents directory)
#
# This script copies them to ./logs/ in the project root.

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
LOCAL_LOGS_DIR="$PROJECT_DIR/logs"

# App package name (adjust if different)
APP_PACKAGE="com.shrinky.app"

echo "📂 Pulling performance logs from device..."
echo "   Project: $PROJECT_DIR"
echo "   Package: $APP_PACKAGE"

# Create local logs directory
mkdir -p "$LOCAL_LOGS_DIR"

# Method 1: Try adb pull from app documents directory
DEVICE_LOGS_DIR="/sdcard/Android/data/$APP_PACKAGE/files/perf_logs"
DEVICE_LOGS_DIR_ALT="/data/data/$APP_PACKAGE/app_flutter/perf_logs"

echo ""
echo "Trying standard path..."
if adb shell "ls $DEVICE_LOGS_DIR" 2>/dev/null; then
    adb pull "$DEVICE_LOGS_DIR/" "$LOCAL_LOGS_DIR/" 2>/dev/null && echo "✅ Logs pulled from $DEVICE_LOGS_DIR" || true
fi

echo "Trying app_flutter path (requires debuggable build)..."
if adb shell "run-as $APP_PACKAGE ls app_flutter/perf_logs" 2>/dev/null; then
    # Use tar over adb stdout to bypass Android 11+ /sdcard permission restrictions
    adb shell "run-as $APP_PACKAGE tar c -C app_flutter/perf_logs ." > "$LOCAL_LOGS_DIR/logs.tar" 2>/dev/null
    if [ -s "$LOCAL_LOGS_DIR/logs.tar" ]; then
        tar -xf "$LOCAL_LOGS_DIR/logs.tar" -C "$LOCAL_LOGS_DIR/" 2>/dev/null
        rm "$LOCAL_LOGS_DIR/logs.tar"
        echo "✅ Logs pulled via run-as (tar pipe)"
    else
        rm -f "$LOCAL_LOGS_DIR/logs.tar"
    fi
fi

echo ""
echo "📊 Logs available at: $LOCAL_LOGS_DIR/"
echo ""

# List log files
if ls "$LOCAL_LOGS_DIR"/*.jsonl 1>/dev/null 2>&1; then
    echo "Log files found:"
    for f in "$LOCAL_LOGS_DIR"/*.jsonl; do
        LINES=$(wc -l < "$f" | tr -d ' ')
        SIZE=$(du -h "$f" | cut -f1)
        echo "  $(basename "$f")  ($LINES events, $SIZE)"
    done
    
    echo ""
    echo "💡 Quick analysis commands:"
    echo "   # View all optimizations:"
    echo "   cat $LOCAL_LOGS_DIR/*.jsonl | jq 'select(.cat==\"optimization\")'"
    echo ""
    echo "   # View cache hits vs misses:"
    echo "   cat $LOCAL_LOGS_DIR/*.jsonl | jq 'select(.cat==\"cache_hit\" or .cat==\"cache_miss\")'"
    echo ""
    echo "   # View memory snapshots:"
    echo "   cat $LOCAL_LOGS_DIR/*.jsonl | jq 'select(.cat | test(\"memory|optimization|image_load\")) | {cat, memory_mb, elapsed_ms}'"
    echo ""
    echo "   # View all errors:"
    echo "   cat $LOCAL_LOGS_DIR/*.jsonl | jq 'select(.cat==\"error\")'"
    echo ""
    echo "   # Timeline of all events:"
    echo "   cat $LOCAL_LOGS_DIR/*.jsonl | jq '{idx, cat, elapsed_ms, time_ms, reason, memory_mb}'"
else
    echo "⚠️  No log files found yet. Run the app in debug mode first."
fi
