#!/usr/bin/env bash
# Generates Google's own Android outputs for Hand Landmarker, Gesture
# Recognizer, Pose Landmarker and Face Detector, on the CPU and the GPU, on a
# connected device or emulator, through Google's C API alone: no Dart and no
# package code. It is the Android counterpart of prepare_gpu_reference.py,
# whose official Python wheel has no Android build.
#
# usage: prepare_android_gpu_reference.sh <adb serial> <output dir>
# needs: adb, the Android NDK (ANDROID_NDK_HOME or ANDROID_NDK_LATEST_HOME),
#        curl, sha256sum or shasum, and the four models in ../../models
#        (dart tool/download_models.dart hand_landmarker gesture_recognizer
#        pose_landmarker face_detector).
#
# The library is the one the package pins (mediapipe-core's
# family_runtimes.dart), downloaded from Google's 1.3.0 prebuilts and checked
# against that pin. The output directory gets cpu.json and gpu.json, the
# device's logcat for each run, and provenance.json.
set -euo pipefail
serial=${1:?usage: prepare_android_gpu_reference.sh <adb serial> <output dir>}
out=${2:?usage: prepare_android_gpu_reference.sh <adb serial> <output dir>}
here=$(cd "$(dirname "$0")" && pwd)
vision=$(cd "$here/../.." && pwd)
repo=$(cd "$vision/../.." && pwd)
adb=(adb -s "$serial")
mkdir -p "$out"
out=$(cd "$out" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

sha() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }

abi=$("${adb[@]}" shell getprop ro.product.cpu.abi | tr -d '\r')
case $abi in
  x86_64) triple=x86_64-linux-android ;;
  arm64-v8a) triple=aarch64-linux-android ;;
  *) echo "Unsupported ABI $abi" >&2; exit 1 ;;
esac
pins=$repo/packages/mediapipe-core/lib/src/native_assets/family_runtimes.dart
path="vision/android_$abi/libmediapipe_tasks_vision.so"
pinned=$(grep -A1 "'$path'" "$pins" | tail -1 | tr -dc '0-9a-f')
# The pinned archive's bucket folder: "1.3.0" for a release, "20261203" for a
# nightly (whose familyRuntimeVersion is "1.3.0-nightly.20261203").
folder=$(sed -n "s#^ *'mediapipe_tasks_c/\([^/']*\)/mediapipe_tasks_c_.*#\1#p" "$pins")
[ ${#pinned} = 64 ] || { echo "No pin for $path in $pins" >&2; exit 1; }
[ -n "$folder" ] || { echo "No archive folder in $pins" >&2; exit 1; }
url="https://storage.googleapis.com/mediapipe-assets/prebuilts/mediapipe_tasks_c/$folder/$path"
for attempt in 1 2 3 4; do
  curl -fsSL --retry 3 -o "$work/libmediapipe_tasks_vision.so" "$url" && break
  [ "$attempt" = 4 ] && exit 1
  sleep 10
done
library=$(sha "$work/libmediapipe_tasks_vision.so")
[ "$library" = "$pinned" ] || { echo "$path is $library, pinned $pinned" >&2; exit 1; }

ndk=${ANDROID_NDK_HOME:-${ANDROID_NDK_LATEST_HOME:-}}
[ -n "$ndk" ] || { echo "Set ANDROID_NDK_HOME" >&2; exit 1; }
host=$(ls "$ndk/toolchains/llvm/prebuilt" | head -1)
"$ndk/toolchains/llvm/prebuilt/$host/bin/${triple}28-clang" -O1 -Wall -Werror \
  -I"$repo/packages/mediapipe-core/native/include" "$here/android_gpu_reference.c" \
  -L"$work" -lmediapipe_tasks_vision -o "$work/android_gpu_reference"
if "$ndk/toolchains/llvm/prebuilt/$host/bin/llvm-readelf" -d "$work/libmediapipe_tasks_vision.so" |
    grep -q libc++_shared; then
  cp "$ndk/toolchains/llvm/prebuilt/$host/sysroot/usr/lib/$triple/libc++_shared.so" "$work/"
fi

declare -A samples=(
  [thumb_up.jpg]=landmark_tasks/thumb_up.jpg
  [pose.jpg]=landmark_tasks/pose.jpg
  [portrait.jpg]=face_detection/landmark-ex1.jpg
)
models=(hand_landmarker.task gesture_recognizer.task pose_landmarker_lite.task
        blaze_face_short_range.tflite)
device=/data/local/tmp/android_gpu_reference
"${adb[@]}" shell rm -rf "$device"
"${adb[@]}" shell mkdir -p "$device/models" "$device/samples"
"${adb[@]}" push "$work"/*.so "$work/android_gpu_reference" "$device/" >/dev/null
for model in "${models[@]}"; do
  "${adb[@]}" push "$vision/models/$model" "$device/models/" >/dev/null
done
for name in "${!samples[@]}"; do
  "${adb[@]}" push "$vision/test/fixtures/${samples[$name]}" "$device/samples/$name" >/dev/null
done
"${adb[@]}" shell chmod 755 "$device/android_gpu_reference"
for delegate in cpu gpu; do
  "${adb[@]}" logcat -c || true
  "${adb[@]}" shell "cd $device && LD_LIBRARY_PATH=$device ./android_gpu_reference $delegate $device/models $device/samples" \
    > "$out/$delegate.json"
  "${adb[@]}" logcat -d > "$out/$delegate.logcat.txt" || true
  python3 -I -c 'import json, sys; json.load(open(sys.argv[1]))' "$out/$delegate.json"
done
# A GPU run that fell back to the CPU, or never reached LiteRT's GPU
# accelerator, is no GPU reference.
grep -q "GPU accelerator registered" "$out/gpu.logcat.txt" ||
  { echo "The GPU run did not register LiteRT's GPU accelerator" >&2; exit 1; }
renderer=$("${adb[@]}" shell dumpsys SurfaceFlinger | grep -m1 -i "GLES:" | tr -d '\r' || true)
python3 -I - "$out" "$library" "$url" "$abi" "$renderer" \
  "$("${adb[@]}" shell getprop ro.build.fingerprint | tr -d '\r')" \
  "$("${adb[@]}" shell getprop ro.kernel.qemu | tr -d '\r')" <<'PY'
import hashlib, json, sys
from pathlib import Path
out, library, url, abi, renderer, fingerprint, qemu = sys.argv[1:]
out = Path(out)
gpu_lines = sorted({line.split(": ", 1)[-1].strip()
                    for line in (out / "gpu.logcat.txt").read_text(errors="replace").splitlines()
                    if any(key in line for key in ("GPU accelerator", "OpenGL", "OpenCL"))})
(out / "provenance.json").write_text(json.dumps({
    "source": "Google's C API (tool/android_gpu_reference/android_gpu_reference.c), no package code",
    "library_url": url, "library_sha256": library, "abi": abi,
    "device_fingerprint": fingerprint, "emulator": qemu == "1",
    "surfaceflinger_gles": renderer, "gpu_log": gpu_lines,
    "files": {name: hashlib.sha256((out / name).read_bytes()).hexdigest()
              for name in ("cpu.json", "gpu.json")},
}, indent=2) + "\n")
PY
echo "Google's Android references: $out"
