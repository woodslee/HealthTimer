#!/bin/bash
set -euo pipefail

task_root="$(cd "$(dirname "$0")/.." && pwd)"
test_dir="$(mktemp -d "${TMPDIR:-/tmp}/HealthTimer-tests.XXXXXX")"
trap 'rm -rf "$test_dir"' EXIT

xcrun swiftc -parse-as-library -swift-version 5 \
    -module-cache-path "$test_dir/ModuleCache" \
    "$task_root/HealthTimer/ClockLayout.swift" \
    "$task_root/HealthTimer/FlipClockSettings.swift" \
    "$task_root/HealthTimer/TrainingModels.swift" \
    "$task_root/HealthTimer/WindowPlacement.swift" \
    "$task_root/HealthTimer/FlipCountSettings.swift" \
    "$task_root/HealthTimer/FlipCountSession.swift" \
    "$task_root/Tests/HealthTimerRegressionTests.swift" \
    -o "$test_dir/HealthTimerRegressionTests"

"$test_dir/HealthTimerRegressionTests"
