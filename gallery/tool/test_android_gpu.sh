#!/usr/bin/env bash
# Hand Landmarker, Gesture Recognizer, Pose Landmarker and Face Detector on an
# Android emulator's GPU and CPU: Google's own outputs first, through its C
# API on this device (prepare_android_gpu_reference.sh), checked against the
# references in packages/mediapipe-task-vision/test/fixtures/android_gpu/,
# then the package's, from integration_test/sdk_android_gpu_test.dart, checked
# against Google's. Start the emulator with `-gpu guest`, whose OpenGL ES 3.1
# LiteRT's GPU accelerator needs; `swiftshader_indirect` offers 3.0 only.
#
# usage: test_android_gpu.sh <device> <output dir>
set -euo pipefail
device=${1:?usage: test_android_gpu.sh <device> <output dir>}
out=${2:?usage: test_android_gpu.sh <device> <output dir>}
mkdir -p "$out"
out=$(cd "$out" && pwd)
gallery=$(cd "$(dirname "$0")/.." && pwd)
vision=$gallery/../packages/mediapipe-task-vision
tool=$vision/tool/android_gpu_reference
adb -s "$device" shell getprop ro.hardware.egl | tr -d '\r' | sed 's/^/EGL driver: /'
bash "$tool/prepare_android_gpu_reference.sh" "$device" "$out/reference"
python3 -I "$tool/compare_android_gpu_reference.py" "$out/reference" \
  "$vision/test/fixtures/android_gpu" | tee "$out/fixture-comparison.txt"
references=$(python3 -I - "$out/reference" <<'PY'
import base64, json, sys
from pathlib import Path
out = Path(sys.argv[1])
both = {d: json.loads((out / f'{d}.json').read_text()) for d in ('cpu', 'gpu')}
print(base64.b64encode(json.dumps(both, separators=(',', ':')).encode()).decode())
PY
)
cd "$gallery"
adb -s "$device" logcat -c || true
# The device log is streamed to the host while the test runs, so it survives
# an emulator that goes offline.
adb -s "$device" logcat > "$out/logcat.txt" 2>&1 &
logcat=$!
rc=0
# Flutter draws with Skia here, not Impeller: in `-gpu guest` mode Impeller's
# OpenGL ES backend takes the emulator down within two minutes of the app's
# start (the device went offline in 4 runs of 4 with Impeller and stayed up
# in 12 of 12 without, December 1, 2026). IMPELLER_FLAG overrides it.
timeout --kill-after=30 1200 flutter test -d "$device" \
  "${IMPELLER_FLAG:---no-enable-impeller}" \
  integration_test/sdk_android_gpu_test.dart \
  --dart-define=ANDROID_GPU_REFERENCE="$references" \
  --reporter expanded 2>&1 | tee "$out/flutter-test.log" || rc=$?
kill "$logcat" 2>/dev/null || true
grep '^ANDROID_GPU ' "$out/flutter-test.log" > "$out/records.txt" || true
cat "$out/records.txt"
[ "$rc" = 0 ] || exit "$rc"
grep -q 'All tests passed!' "$out/flutter-test.log" ||
  { echo "::error::sdk_android_gpu_test exited 0 without 'All tests passed!'"; exit 1; }
# The app's own GPU runs went through LiteRT's GPU accelerator.
grep -q 'GPU accelerator registered' "$out/logcat.txt" ||
  { echo "::error::LiteRT's GPU accelerator never registered in the app"; exit 1; }
