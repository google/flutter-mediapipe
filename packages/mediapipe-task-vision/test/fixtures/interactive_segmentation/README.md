# Interactive Segmenter references

`cats_and_dogs.jpg` is the unchanged sample image used by Google's
[official notebook](https://github.com/google-ai-edge/mediapipe-samples/blob/main/examples/interactive_segmentation/python/interactive_segmenter.ipynb),
downloaded from `https://storage.googleapis.com/mediapipe-assets/cats_and_dogs.jpg`.
Its URL and SHA-256 are recorded in `official_reference.json`.

The raw RGB input is the official JPEG decode sampled at every fourth row and
column, cropped to 299 columns. It intentionally has an odd width for padding
tests. Reference masks are little-endian float32, losslessly gzip-compressed.
The report records uncompressed hashes, dimensions, exact complete stroke
histories and native/API/model provenance. The models are never modified.

## MediaPipe 1.3.0 goldens

The suite compares the bundled library's masks with `mediapipe-1.3.0/`, not
with the 1.2.3 masks below: 1.3.0, the release these goldens began with, runs the
model's hybrid int8 convolutions on XNNPACK instead of TensorFlow Lite's
builtin kernels, so every desktop mask changed (blank most of all). They were
made before PyPI had a 1.3.0 Python wheel, so they come from the C library
itself, through the package, with no change to the model or the inputs: run
the stateful CPU test with `MEDIAPIPE_IS_GOLDEN_DUMP` set to an empty folder
on the host the set is for, then
`tool/pack_interactive_segmenter_goldens.py --set <name> <folder>`.

MediaPipe 1.4.0, which the package loads now, changed the masks again on
arm64: by up to 0.0153 on Linux arm64 and 1.2e-4 on macOS, with no pixel
crossing 0.5. On x64 its masks stay inside the bounds already recorded. So
the two arm64 sets were dumped again from the 1.4.0 library, the x64 set was
kept, and the folder keeps its name; `goldens.json` records each.

XNNPACK's results depend on the CPU, so `goldens.json` picks a set and a
tolerance for each host by `Abi.current()`, and records where each set was
dumped and why each tolerance is what it is. Each value is the largest
difference measured between CPUs, rounded up, and never below the 1e-6 the
1.2.3 masks were held to. The macOS set comes from GitHub's M1 runners;
an Apple M4 Max differs from it by up to 0.26, so the suite fails on M4-class
Macs until a set for them is added. Windows x64 has no set: the package withdraws the
task there. The 1.2.3 masks below stay for the gallery's phone references
(`gallery/tool/generate_sdk_references.py`); Android's 1.3.0 output matches
Android's 1.2.3 output.

## MediaPipe 1.2.3 references

Regenerate with `tool/generate_interactive_segmenter_reference.py` using a
Python environment containing Google's `mediapipe` 1.2.3 wheel for macOS arm64
(core's `releaseReferenceWheels`). The generator refuses a different native
library or model hash. The other vision references come from Google's 1.1.0
release candidate (core's `referenceWheels`), but 1.2.3's masks differ from
its by up to the whole confidence range, for lassos and the blank image most
of all, so these come from the release the package loads.
It can also import an extracted wheel using `--python-package-root`.

Coverage includes file and raw inputs, repeated requests, partial strokes,
multiple positive strokes, negative strokes, lasso, undo by resubmitting a
shorter history, RGBA, blank input and image replacement. Three cases show
how Google's graph reads strokes: a lasso is the bounding box of its points
(the open outline and the two opposite corners give `raw-lasso`'s mask), and
an unfinished Exclude stroke reads as the finished one (`raw-negative`'s).
Six cases send strokes as the gallery's editor does: an Exclude drag down
the dog, finished and in progress (one mask, since Google reads both the
same); a lasso before the pointer lifts, the one case where the completed
flag changes the mask; and a lasso with an Exclude drag, two lassos, and an
Include, a lasso and an Exclude drag together. The generator asserts that
each of these strokes changes the mask, so a wrapper that dropped or misread
one could not still match. Cases with the same mask share one file. The
`summaries` section reduces three Exclude and Lasso histories on the whole
photo to a 16 x 8 grid of cell means, the mean and the foreground share, for
the gallery's phone tests; those masks are not stored. The Exclude summary's
drag removes most of the dog, and the generator asserts that dropping it
moves the grid by more than 0.05, against the phones' 0.02. The blank image
produces a nonempty mask with this official model; references preserve that
behavior. Timings here are observations from reference generation, not warmed
Flutter performance benchmarks.

An empty stroke list fails inside Google's decoder graph and leaves it in an
error state until the image is reset. The Dart API must reject this input before
native calls. GPU initialization in Google's 1.1.0 macOS wheel failed because
the stroke calculator requests GLSL 330 in its OpenGL 2.1 context; the 1.2.3
wheel creates a GPU segmenter, but it answers with a 4-channel 8-bit image
instead of a confidence mask. CPU is the only qualified backend for this
runtime; do not silently fall back from GPU.
