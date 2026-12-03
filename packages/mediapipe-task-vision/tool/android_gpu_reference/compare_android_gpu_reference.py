"""Compares fresh Android references (prepare_android_gpu_reference.sh) with
the checked-in ones in test/fixtures/android_gpu/: same detections, labels and
counts, box edges within a pixel, every other number within the tolerance.

usage: python3 -I compare_android_gpu_reference.py <fresh dir> <fixture dir>
"""
import json
import sys
from pathlib import Path

# The emulator's GPU is SwiftShader, Google's library and the image decoder are
# pinned, so the numbers repeat across runners to within this (measured
# across runners in the tolerance runs; see the fixture README).
TOLERANCE = 1e-4
BOX_PIXELS = 1


def flatten(value, path, numbers, labels):
    if isinstance(value, dict):
        for key in sorted(value):
            flatten(value[key], f'{path}.{key}', numbers, labels)
    elif isinstance(value, list):
        labels.append((f'{path}#len', len(value)))
        for i, item in enumerate(value):
            flatten(item, f'{path}[{i}]', numbers, labels)
    elif isinstance(value, str):
        labels.append((path, value))
    else:
        numbers.append((path, float(value)))


def main(fresh, fixture):
    worst = 0.0
    failures = []
    for delegate in ('cpu', 'gpu'):
        for task in ('hand', 'gesture', 'pose', 'face'):
            got, want = ([], []), ([], [])
            flatten(json.loads((Path(fresh) / f'{delegate}.json').read_text())[task], task, *got)
            flatten(json.loads((Path(fixture) / f'{delegate}.json').read_text())[task], task, *want)
            if got[1] != want[1]:
                failures.append(f'{delegate} {task}: labels or counts differ: {got[1]} != {want[1]}')
                continue
            task_worst = 0.0
            for (path, a), (_, b) in zip(got[0], want[0]):
                limit = BOX_PIXELS if '.box[' in path else TOLERANCE
                diff = abs(a - b)
                if '.box[' not in path:
                    task_worst = max(task_worst, diff)
                if diff > limit:
                    failures.append(f'{delegate} {path}: {a} != {b} (limit {limit})')
            worst = max(worst, task_worst)
            print(f'{delegate} {task}: largest difference {task_worst:.3g}')
    for failure in failures:
        print(failure)
    print(f'largest difference {worst:.3g}, tolerance {TOLERANCE}')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main(*sys.argv[1:3]))
