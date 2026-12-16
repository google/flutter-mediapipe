"""Generate independent GPU references on the machine that runs the Dart tests.

Does not change checked-in goldens, models, task code or test tolerances.
The default creates an isolated Python environment from the host's checksum-pinned
wheel (core's referenceWheels: Metal on macOS arm64, OpenGL ES on Linux x64
and arm64).
--python reuses an existing environment; the generators still verify its native
library, runtime version, model digests and input fixture bytes.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import urllib.request

PACKAGE = Path(__file__).resolve().parents[1]
REPO = PACKAGE.parents[1]
sys.path.insert(0, str(REPO / "packages/mediapipe-core/tool"))
from consumer_packages import core_hook_defines  # noqa: E402
from official_wheels import pinned_venv, reference_wheel  # noqa: E402
from tool_helpers import digest  # noqa: E402

FACE_TASKS = (("face_detector", "face_detection"),
              ("face_landmarker", "face_landmarker"))
FACE_FILES = (
    "face_detection/official_gpu_reference.json",
    "face_detection/official_gpu_video_reference.json",
    "face_landmarker/official_gpu_reference.json",
)
# Every suite reading a GPU reference under MEDIAPIPE_GPU_REFERENCE_DIR needs
# its references generated here; a missing one fails the suite at load time.
OBJECT_TASKS = (("object_detector", "object_detection"),)
OBJECT_FILES = (
    "object_detection/official_gpu_reference.json",
    "object_detection/official_gpu_video_reference.json",
)
# Hand Landmarker alone (--hand), or with Gesture, Pose and Holistic
# (--landmark-tasks), from the shared landmark generator.
HAND_TASKS = (("landmark_tasks", "landmark_tasks"),)
HAND_FILES = ("landmark_tasks/official_gpu_reference.json",)
# Image Classifier and Image Embedder; Image Segmenter (IMAGE mode on GPU).
IMAGE_TASKS = (("image_tasks", "image_tasks"),)
IMAGE_FILES = ("image_tasks/official_gpu_reference.json",)
SEGMENTER_TASKS = (("segmenter_tasks", "segmenter_tasks"),)
SEGMENTER_FILES = ("segmenter_tasks/official_gpu_reference.json",)
# The same tasks' CPU references, for a --test root whose suites also run
# their CPU cases: the wheel's CPU output drifts between hosts.
CPU_REFERENCES = {
    "object": ([("object_detector", "object_detection")],
               ["object_detection/official_reference.json",
                "object_detection/official_video_reference.json"]),
    "landmark": ([("landmark_tasks", "landmark_tasks")],
                 ["landmark_tasks/official_reference.json"]),
    "image": ([("image_tasks", "image_tasks")], ["image_tasks/official_reference.json"]),
    "segmenter": ([("segmenter_tasks", "segmenter_tasks")],
                  ["segmenter_tasks/official_reference.json"]),
}


def difference(reference, current):
    """Record host differences in the official API, never adjust expectations."""
    groups = {}
    structural = []

    def visit(old, new, path):
        if isinstance(old, dict) and isinstance(new, dict):
            if old.keys() != new.keys():
                structural.append(path + ": object keys differ")
            for key in old.keys() & new.keys():
                visit(old[key], new[key], path + "." + key)
        elif isinstance(old, list) and isinstance(new, list):
            if len(old) != len(new):
                structural.append(path + ": list length differs")
            for i, (left, right) in enumerate(zip(old, new)):
                visit(left, right, f"{path}[{i}]")
        elif isinstance(old, (int, float)) and not isinstance(old, bool):
            if not isinstance(new, (int, float)):
                structural.append(path + ": numeric type differs")
                return
            group = next((name for name in (
                "face_landmarks", "face_blendshapes",
                "facial_transformation_matrixes", "bounding_box",
                "keypoints", "categories", "hand_world_landmarks",
                "hand_landmarks", "handedness",
            ) if "." + name in path), "other")
            error = abs(old - new)
            item = groups.setdefault(group, {"maximum_absolute_error": 0.0,
                                             "values": 0, "path": None})
            item["values"] += 1
            if error > item["maximum_absolute_error"]:
                item.update(maximum_absolute_error=error, path=path,
                            checked_in=old, same_host=new)
        elif old != new:
            structural.append(path + ": value differs")

    visit(reference["cases"], current["cases"], "cases")
    return {"numeric_groups": groups, "structural_differences": structural}


def test_root(destination, groups):
    """Builds a root package for the Dart suites of the face tasks and [groups]
    (object, hand, landmark, image, segmenter).

    Only the root package's user_defines reach a build hook, so an isolated
    root selects exactly these tasks, and a local library folder when
    MEDIAPIPE_ASSET_SOURCE names one. On macOS the other tasks' suites run
    through test_macos_references.py.
    """
    if destination.exists():
        shutil.rmtree(destination)
    (destination / "test").mkdir(parents=True)
    folders = ["support", "fixtures/face_detection", "fixtures/face_landmarker",
               "fixtures/linux_gl"]
    tests = ["face_detector_test.dart", "face_landmarker_test.dart"]
    models = ["blaze_face_short_range.tflite", "face_landmarker.task"]
    tasks = ["face_detector", "face_landmarker"]
    if "object" in groups:
        folders.append("fixtures/object_detection")
        tests.append("object_detector_test.dart")
        models.append("efficientdet_lite0_float32.tflite")
        tasks.append("object_detector")
    if "hand" in groups or "landmark" in groups:
        folders.append("fixtures/landmark_tasks")
        tests.append("landmark_tasks_test.dart")
        models.append("hand_landmarker.task")
        tasks.append("hand_landmarker")
    if "landmark" in groups:
        models += ["gesture_recognizer.task", "pose_landmarker_lite.task",
                   "holistic_landmarker.task"]
        tasks += ["gesture_recognizer", "pose_landmarker", "holistic_landmarker"]
    if "image" in groups:
        folders.append("fixtures/image_tasks")
        tests.append("image_tasks_test.dart")
        models += ["efficientnet_lite0_float32.tflite", "mobilenet_v3_small.tflite"]
        tasks += ["image_classifier", "image_embedder"]
    if "segmenter" in groups:
        folders.append("fixtures/segmenter_tasks")
        tests.append("segmenter_tasks_test.dart")
        models += ["deeplab_v3.tflite"]
        tasks += ["image_segmenter"]
    if "c_api" in groups:
        if "fixtures/landmark_tasks" not in folders:
            folders.append("fixtures/landmark_tasks")
        tests.append("linux_c_api_gpu_test.dart")
        for model, task in (("hand_landmarker.task", "hand_landmarker"),
                            ("gesture_recognizer.task", "gesture_recognizer"),
                            ("pose_landmarker_lite.task", "pose_landmarker"),
                            ("holistic_landmarker.task", "holistic_landmarker"),
                            ("mobilenet_v3_small.tflite", "image_embedder")):
            if model not in models:
                models.append(model)
            if task not in tasks:
                tasks.append(task)
    for folder in folders:
        shutil.copytree(PACKAGE / "test" / folder, destination / "test" / folder)
    for name in tests:
        shutil.copyfile(PACKAGE / "test" / name, destination / "test" / name)
    (destination / "models").mkdir()
    for name in models:
        shutil.copyfile(PACKAGE / "models" / name, destination / "models" / name)
    (destination / "pubspec.yaml").write_text(f"""name: mediapipe_gpu_face_tests
publish_to: none
environment:
  sdk: ^3.12.0
dependencies:
  mediapipe_vision:
    path: {PACKAGE}
dependency_overrides:
  mediapipe_core:
    path: {PACKAGE.parent / 'mediapipe-core'}
dev_dependencies:
  crypto: ^3.0.6
  test: ^1.31.0
hooks:
  user_defines:
{core_hook_defines()}    mediapipe_vision:
      tasks: [{", ".join(tasks)}]
""")
    return destination, ["test/" + name for name in tests]


def c_api_references(output, target, env):
    """Writes Google's own CPU and GPU outputs for Hand Landmarker, Gesture
    Recognizer, Pose Landmarker (alone and with its segmentation masks), Face
    Detector, Holistic Landmarker and Image Embedder on this Linux host to
    [output]/c_api, through Google's C API alone: the program is
    tool/android_gpu_reference/android_gpu_reference.c, with no Dart and no
    package code, linked against the library the package pins.

    Google's reference wheel does not run the first four on the Linux GPU
    ("Some ops are not accelerated"), and Google's 1.0.1 Linux wheel failed
    to open Holistic's blendshapes model there and aborted the embedder, so
    test/linux_c_api_gpu_test.dart compares the package with these, as
    sdk_android_gpu_test.dart does on Android.
    """
    arch = {"linux/x64": "linux_x86_64", "linux/arm64": "linux_arm64"}[target]
    core = REPO / "packages/mediapipe-core"
    pins = (core / "lib/src/native_assets/family_runtimes.dart").read_text()
    path = f"vision/{arch}/libmediapipe_tasks_vision.so"
    pinned = re.search(re.escape(f"'{path}',") + r"\s*'([0-9a-f]{64})'", pins)
    # The bucket folder of the pinned archive: "1.3.0" for a release, but
    # "20261203" for a nightly, whose familyRuntimeVersion is
    # "1.3.0-nightly.20261203".
    folder = re.search(r"'mediapipe_tasks_c/([^/']+)/mediapipe_tasks_c_", pins)
    if not pinned or not folder:
        raise SystemExit(f"No pin for {path} in family_runtimes.dart")
    url = ("https://storage.googleapis.com/mediapipe-assets/prebuilts/"
           f"mediapipe_tasks_c/{folder.group(1)}/{path}")
    destination = output / "c_api"
    work = destination / "work"
    if destination.exists():
        shutil.rmtree(destination)
    (work / "samples").mkdir(parents=True)
    library = work / "libmediapipe_tasks_vision.so"
    urllib.request.urlretrieve(url, library)
    sha256 = hashlib.sha256(library.read_bytes()).hexdigest()
    if sha256 != pinned.group(1):
        raise SystemExit(f"{path} is {sha256}, pinned {pinned.group(1)}")
    program = work / "c_api_reference"
    subprocess.run([
        "cc", "-O1", "-Wall", "-Werror", f"-I{core / 'native/include'}",
        str(PACKAGE / "tool/android_gpu_reference/android_gpu_reference.c"),
        f"-L{work}", "-lmediapipe_tasks_vision", "-o", str(program),
    ], check=True)
    for name, source in (("thumb_up.jpg", "landmark_tasks/thumb_up.jpg"),
                         ("pose.jpg", "landmark_tasks/pose.jpg"),
                         ("portrait.jpg", "face_detection/landmark-ex1.jpg")):
        shutil.copyfile(PACKAGE / "test/fixtures" / source, work / "samples" / name)
    run_env = {**env, "LD_LIBRARY_PATH":
               f"{work}:{env.get('LD_LIBRARY_PATH', '')}".rstrip(":")}
    logs = {}
    for delegate in ("cpu", "gpu"):
        result = subprocess.run(
            [str(program), delegate, str(PACKAGE / "models"), str(work / "samples"),
             "pose-masks"],
            env=run_env, capture_output=True, text=True, errors="replace")
        # The JSON is the program's last write; anything the library printed
        # to stdout before it is log.
        start = result.stdout.rfind('{"delegate"')
        logs[delegate] = result.stderr + (result.stdout[:start] if start > 0 else "")
        (output / f"c_api_{delegate}.log").write_text(logs[delegate])
        if result.returncode != 0 or start < 0:
            print(logs[delegate][-3000:], flush=True)
            raise SystemExit(f"Google's C API failed on the {delegate.upper()} "
                             f"(exit {result.returncode})")
        reference = json.loads(result.stdout[start:])
        (destination / f"{delegate}.json").write_text(json.dumps(reference) + "\n")
    # A GPU run that never reached LiteRT's GPU accelerator is no GPU
    # reference.
    if "GPU accelerator registered" not in logs["gpu"]:
        raise SystemExit("The GPU run did not register LiteRT's GPU accelerator")
    (destination / "provenance.json").write_text(json.dumps({
        "source": "Google's C API (tool/android_gpu_reference/"
                  "android_gpu_reference.c), no package code",
        "library_url": url, "library_sha256": sha256,
        "os": platform.platform(), "machine": platform.machine(),
        "renderer_override": os.environ.get("force_gl_renderer"),
        "gpu_log": sorted({line.strip() for line in logs["gpu"].splitlines()
                           if any(key in line for key in
                                  ("GPU accelerator", "OpenGL", "OpenCL"))}),
        "files": {name: digest(destination / name)
                  for name in ("cpu.json", "gpu.json")},
    }, indent=2) + "\n")
    shutil.rmtree(work)
    print(f"Google's C API references: {destination}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--python", type=Path,
                        help="Existing Python with this host's pinned MediaPipe")
    parser.add_argument("--output-dir", type=Path, default=REPO / "build/gpu-reference")
    parser.add_argument("--test", action="store_true",
                        help="Also run both Dart face suites with these references")
    # Opt-in because the public-runtime comparison job downloads face models only.
    parser.add_argument("--object-detector", action="store_true",
                        help="Also generate Object Detector references, for a "
                             "checkout whose object detection model is present")
    parser.add_argument("--hand", action="store_true",
                        help="Also generate Hand Landmarker references, for a "
                             "checkout whose hand model is present")
    parser.add_argument("--landmark-tasks", action="store_true",
                        help="Also generate Hand, Gesture and Pose Landmarker "
                             "references (no Holistic GPU reference from the "
                             "wheel; --c-api-tasks covers it on Linux)")
    parser.add_argument("--c-api-tasks", action="store_true",
                        help="On Linux, also compare Hand, Gesture, Pose (and "
                             "its masks), Face Detector, Holistic and Image "
                             "Embedder with Google's C API on this host, CPU "
                             "and GPU (no GPU reference from the wheel for "
                             "them on Linux)")
    parser.add_argument("--image-tasks", action="store_true",
                        help="Also generate Image Classifier and Embedder references")
    parser.add_argument("--segmenter-tasks", action="store_true",
                        help="Also generate Image Segmenter references (IMAGE mode)")
    args = parser.parse_args()
    groups = {name for name, selected in [
        ("object", args.object_detector), ("hand", args.hand),
        ("landmark", args.landmark_tasks), ("c_api", args.c_api_tasks),
        ("image", args.image_tasks),
        ("segmenter", args.segmenter_tasks)] if selected}
    landmarks = bool(groups & {"hand", "landmark"})
    tasks = (FACE_TASKS + (OBJECT_TASKS if "object" in groups else ())
             + (HAND_TASKS if landmarks else ())
             + (IMAGE_TASKS if "image" in groups else ())
             + (SEGMENTER_TASKS if "segmenter" in groups else ()))
    files = (FACE_FILES + (OBJECT_FILES if "object" in groups else ())
             + (HAND_FILES if landmarks else ())
             + (IMAGE_FILES if "image" in groups else ())
             + (SEGMENTER_FILES if "segmenter" in groups else ()))
    # The tasks this GPU's references cover: no Holistic on either and no
    # embedder on Linux, and Pose without masks. The wheel predates Google's
    # 1.3.0 library: on Metal it failed to open Holistic's blendshapes model;
    # on OpenGL ES Google's 1.0.1 Linux wheel failed to open it and aborted
    # the embedder (VISION_TASKS_STATUS.md, [e] and [f]), and the 1.1.0 wheel
    # was not tried there. It also predates the fixes for Pose's GPU masks
    # (before them Metal failed and OpenGL ES returned 8-bit RGBA images). On
    # Linux c_api_references() makes all three with the pinned library; on
    # macOS, where the package offers no Holistic GPU, landmark_tasks_test.dart
    # checks Pose's masks without a GPU reference.
    from cpu_reference import host_target as _host
    on_metal = _host() == "macos/arm64"
    generator_arguments = {
        "landmark_tasks": ["--tasks", "hand,gesture,pose" if "landmark" in groups else "hand",
                           "--no-pose-masks"],
        "image_tasks": ["--tasks", "classifier,embedder" if on_metal else "classifier"],
    }
    # Imported here: cpu_reference imports this module for difference().
    from cpu_reference import host_target, wheel_pin
    target = host_target()
    if target not in ("macos/arm64", "linux/x64", "linux/arm64"):
        raise SystemExit("GPU references require macOS arm64, or Linux x64 or "
                         "arm64.")
    if args.test and groups - {"object"} and target == "macos/arm64":
        raise SystemExit("On macOS, run these tasks' suites with "
                         "tool/test_macos_references.py.")
    wheel_url, wheel_sha256, library_sha256, version = wheel_pin(target)
    metal = target == "macos/arm64"
    if "c_api" in groups and metal:
        raise SystemExit("--c-api-tasks is for Linux.")
    # Face Detector's GPU runs on LiteRT, which Google's reference wheel does
    # not run on the Linux GPU ("Some ops are not accelerated"), so the wheel
    # writes no GPU reference for it there; --c-api-tasks compares it with
    # Google's C API instead. Android's GPU references come from
    # tool/android_gpu_reference/.
    if not metal:
        tasks = tuple(task for task in tasks if task[0] != "face_detector")
        files = tuple(name for name in files
                      if not name.startswith("face_detection/"))
    output = args.output_dir.resolve()
    output.mkdir(parents=True, exist_ok=True)
    # Do not leave a stale receipt if generation or model verification fails.
    provenance = output / "provenance.json"
    if provenance.exists():
        provenance.unlink()
    python = args.python
    if python is None:
        python = pinned_venv(REPO / "build/ci-tmp/gpu-reference-env", reference_wheel(target))
    python = python.absolute()
    env = {**os.environ, "MPLCONFIGDIR": str(output / "matplotlib")}
    summaries = {}
    graphics = {}
    for task, folder in tasks:
        log_file = output / (task + ".log")
        command = [str(python), "-B", str(PACKAGE / "tool" /
                   f"generate_{task}_reference.py"), "--delegate", "gpu",
                   "--output-dir", str(output / folder),
                   *generator_arguments.get(task, [])]
        with log_file.open("w") as log:
            result = subprocess.run(command, env=env, stdout=log,
                                    stderr=subprocess.STDOUT)
        log = log_file.read_text()
        print("\n".join(log.splitlines()[-12:]), flush=True)
        result.check_returncode()
        graphics[task] = sorted(set(re.findall(r"GL version:.*", log)))
        # 1.0.x runs inference on TensorFlow Lite's Metal delegate; 1.1.0's
        # LiteRT GPU accelerator logs the Metal API it initializes instead.
        if metal and not any(line in log for line in (
                "Created TensorFlow Lite delegate for Metal.",
                "Initializing Metal-based API from graph.")):
            raise RuntimeError(f"Official {task} did not confirm Metal creation")
        # Linux tasks run inference through TensorFlow Lite's OpenGL ES backend
        # directly (use_advanced_gpu_api), so no delegate line is logged; the
        # created context is the confirmation.
        if not metal and not any("OpenGL ES" in line for line in graphics[task]):
            raise RuntimeError(f"Official {task} did not create an OpenGL ES context")
    for name in files:
        baseline = PACKAGE / "test/fixtures" / name
        reference = json.loads((output / name).read_text())
        # Only the Mac face, hand and object GPU references are checked in.
        summaries[name] = (difference(json.loads(baseline.read_text()), reference)
                           if baseline.exists() else "no checked-in GPU reference")
    report = {
        "source": "official-python-api", "runtime": "mediapipe==" + version,
        "library_sha256": library_sha256,
        "wheel_url": wheel_url, "wheel_sha256": wheel_sha256,
        "delegate": "GPU", ("metal_confirmed" if metal else "gl_confirmed"): True,
        "os": platform.platform(), "machine": platform.machine(),
        "graphics": graphics, "files": {name: digest(output / name) for name in files},
        "checked_in_reference_differences": summaries,
        "scope": "Official wheel on this host versus checked-in physical-Mac "
                 "GPU references. Dart tests separately compare the native task "
                 "with these independently generated outputs.",
        **({} if metal else {"renderer_override": os.environ.get("force_gl_renderer")}),
    }
    provenance.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(summaries, indent=2), flush=True)
    print(f"Verified official GPU references: {output}", flush=True)
    if "c_api" in groups:
        c_api_references(output, target, env)
        env["MEDIAPIPE_C_API_REFERENCE_DIR"] = str(output / "c_api")
    if args.test:
        env["MEDIAPIPE_GPU_REFERENCE_DIR"] = str(output)
        root, suites = test_root(REPO / "build/gpu-face-tests", groups)
        if "hand" in groups and "landmark" not in groups:
            env["MEDIAPIPE_LANDMARK_TASKS"] = "hand"
        if groups - {"hand"}:
            # These suites run their CPU cases too; compare those, and the
            # face suites' (which then read this directory), with the wheel
            # on this host as well.
            from cpu_reference import FACE_FILES as CPU_FACE_FILES
            from cpu_reference import FACE_TASKS as CPU_FACE_TASKS
            from cpu_reference import generate
            cpu_tasks = list(CPU_FACE_TASKS) + [
                task for group in sorted(groups & CPU_REFERENCES.keys())
                for task in CPU_REFERENCES[group][0]]
            cpu_files = list(CPU_FACE_FILES) + [
                name for group in sorted(groups & CPU_REFERENCES.keys())
                for name in CPU_REFERENCES[group][1]]
            cpu = REPO / "build/gpu-job-cpu-reference"
            generate(cpu, cpu, target, cpu_tasks, cpu_files, python=python)
            env["MEDIAPIPE_CPU_REFERENCE_DIR"] = str(cpu)
        with (output / "dart-tests.log").open("w") as log:
            result = subprocess.run(["dart", "pub", "get"], cwd=root, env=env,
                                    stdout=log, stderr=subprocess.STDOUT)
            if result.returncode == 0:
                # A task's close waits for Google's usage-logging upload, so a
                # slow reply holds a test past the default 30 s; the upload
                # request itself gives up after 60 s.
                result = subprocess.run([
                    "dart", "test", *suites, "--timeout", "180s",
                    "--reporter", "expanded",
                ], cwd=root, env=env, stdout=log, stderr=subprocess.STDOUT)
        print("\n".join((output / "dart-tests.log").read_text().splitlines()[-30:]),
              flush=True)
        result.check_returncode()


if __name__ == "__main__":
    main()
