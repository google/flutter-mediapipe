# Official defaults

Every task option's Dart default must be Google's. `official_defaults.json`
holds Google's default for each field of each MediaPipe Tasks C options
struct, and `test/official_defaults_test.dart` builds every options class of
the six packages with only its required arguments and compares each field
with the table. The test is pure Dart: no native library is loaded, so it runs
on every runner kind (the `official defaults` job in
`.github/workflows/builder.yaml`).

```sh
cd tool/official_defaults
flutter pub get
dart test
```

## Where the table comes from

Up to MediaPipe 1.2.3 the C headers held each default as a C++ member
initializer. Google's commit
[a97a872c](https://github.com/google-ai-edge/mediapipe/commit/a97a872c94af8385cafdbc8036747efccfb114d4)
removed them, so from 1.3.0 on the C structs carry no defaults. The table is
built by `generate.py` from what still states them:

1. **The 1.4.0 C headers** (Google's prebuilt archive,
   `gs://mediapipe-assets/prebuilts/mediapipe_tasks_c/1.4.0/`): each field's
   `// Suggested default: X.` comment, which a97a872c added in place of the
   initializers, and the `(default N)` comments (semantic retriever chunking,
   the generative text tasks' log severity).
2. **`supplement.json`**: the defaults those headers leave unsaid, each one
   quoted from Google's C++ or Python source at a97a872c or from a 1.4.0
   header's prose. `generate.py` fails if a quote is no longer at its source.
   `nested_in` applies an entry to every struct that nests that struct (the
   C++ `ClassifierOptions` initializers apply to `classifier_options` in the
   image, text and audio classifiers and the language detector, and to both
   of the gesture recognizer's classifiers).
3. **The 1.2.3 C headers**, as a cross-check only: where their initializer
   disagrees with the table, the entry carries a `note`.

Each entry names the line it came from in `source`. Regenerate only to move
to a new MediaPipe release, and review the diff:

```sh
python3 -B tool/official_defaults/generate.py
```

## How the test reads the Dart side

* Enum defaults compare by their C constant's name (`RunningMode.image` is
  `MP_RUNNING_MODE_IMAGE`).
* A null `displayNamesLocale` is English, as in Google's C API ("Defaults to
  English").
* A null `maxNumTokens` is the C API's 0 (the model's own budget).
* Doubles compare as the C `float` they become.
* `min_log_severity` is not a user option: the test reads the value the text
  binding writes from its source.
* The semantic retriever needs an embedder; the test gives it one through
  `retrievalBackendFactory`, so no native code runs.

The test also fails when an options struct, or a field with an official
default, has no Dart counterpart in the test, and the other way round.

## Where Google's platforms differ

* **Face detector `min_suppression_threshold`**: the 1.2.3 C header
  initialized it to 0.5; the headers since 1.3.0 suggest 0.3, as Python has.
  The table says 0.3 and carries the 1.2.3 value as a note.
* **Holistic `min_face_suppression_threshold` and
  `min_pose_suppression_threshold`**: 0.3 in every header since 1.2.3 and
  in Python. 0.5.0 of these packages had 0.5.
* **`display_names_locale`**: C++ and Python spell the default "en"; the C
  API takes NULL to mean English.
* **Generative text `max_num_tokens`**: Python's `None` and the C API's 0 both
  mean the model's own budget.

## Not in the table

Options with no official default are left out, and keep the packages' own
choice: the universal embedder's `l2Normalize` (true; the C header states
none), the semantic retriever's `embeddingDimension` (768, the model's),
`delegate` (CPU everywhere), model paths, cache directories, prompts and
other inputs with no default value.
