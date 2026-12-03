// Google's own outputs for Hand Landmarker, Gesture Recognizer, Pose
// Landmarker and Face Detector on an Android device or emulator, or on a
// Linux host, through Google's C API alone (no Dart, no package code), on the
// CPU or the GPU. The Android GPU references in test/fixtures/android_gpu/
// come from it; see prepare_android_gpu_reference.sh and that folder's
// README. On Linux, tool/prepare_gpu_reference.py --c-api-tasks builds and
// runs it for test/linux_c_api_gpu_test.dart.
//
// usage: android_gpu_reference <cpu|gpu> <models dir> <samples dir>
// Prints one JSON object on stdout. The images are decoded by Google's own
// loader (MpImageCreateFromFile), as VisionImage.fromFile does.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "vision/core/image.h"
#include "vision/face_detector/face_detector.h"
#include "vision/gesture_recognizer/gesture_recognizer.h"
#include "vision/hand_landmarker/hand_landmarker.h"
#include "vision/pose_landmarker/pose_landmarker.h"

static void fail(const char* what, int status, char* err) {
  fprintf(stderr, "android_gpu_reference: %s failed (%d): %s\n", what, status,
          err ? err : "(no message)");
  free(err);
  exit(2);
}

static MpImagePtr load(const char* dir, const char* name) {
  char path[1024];
  snprintf(path, sizeof path, "%s/%s", dir, name);
  MpImagePtr image = NULL;
  char* err = NULL;
  int s = MpImageCreateFromFile(path, &image, &err);
  if (s) fail(path, s, err);
  return image;
}

static void base_options(struct MpBaseOptions* base, const char* models,
                         const char* model, int gpu, char* path, size_t size) {
  memset(base, 0, sizeof *base);
  snprintf(path, size, "%s/%s", models, model);
  base->model_asset_path = path;
  base->file_descriptor = -1;
  base->delegate = gpu ? MP_DELEGATE_GPU : MP_DELEGATE_CPU;
  base->host_environment = MP_HOST_ENVIRONMENT_FLUTTER;
#ifdef __ANDROID__
  base->host_system = MP_HOST_SYSTEM_ANDROID;
#else
  base->host_system = MP_HOST_SYSTEM_LINUX;
#endif
  base->host_version = "android-gpu-reference";
}

static void landmarks(const struct MpNormalizedLandmarks* list) {
  printf("[");
  for (uint32_t i = 0; i < list->landmarks_count; ++i) {
    const struct MpNormalizedLandmark* p = &list->landmarks[i];
    printf("%s[%.9g,%.9g,%.9g]", i ? "," : "", p->x, p->y, p->z);
  }
  printf("]");
}

static void categories(const struct MpCategories* list) {
  printf("[");
  for (uint32_t i = 0; i < list->categories_count; ++i) {
    const struct MpCategory* c = &list->categories[i];
    printf("%s{\"name\":\"%s\",\"score\":%.9g}", i ? "," : "",
           c->category_name ? c->category_name : "", c->score);
  }
  printf("]");
}

static void hand(const char* models, const char* samples, int gpu,
                 int gesture) {
  char path[1024];
  char* err = NULL;
  MpImagePtr image = load(samples, "thumb_up.jpg");
  int s;
  if (gesture) {
    struct MpGestureRecognizerOptions o;
    memset(&o, 0, sizeof o);
    base_options(&o.base_options, models, "gesture_recognizer.task", gpu, path,
                 sizeof path);
    o.running_mode = MP_RUNNING_MODE_IMAGE;
    o.num_hands = 1;
    o.min_hand_detection_confidence = o.min_hand_presence_confidence =
        o.min_tracking_confidence = 0.5f;
    o.canned_gestures_classifier_options.max_results = -1;
    o.custom_gestures_classifier_options.max_results = -1;
    MpGestureRecognizerPtr task = NULL;
    s = MpGestureRecognizerCreate(&o, &task, &err);
    if (s) fail("gesture create", s, err);
    MpGestureRecognizerResult r;
    s = MpGestureRecognizerRecognizeImage(task, image, NULL, &r, &err);
    if (s) fail("gesture recognize", s, err);
    printf("\"gesture\":{\"sample\":\"thumb_up.jpg\",\"hands\":[");
    for (uint32_t i = 0; i < r.hand_landmarks_count; ++i) {
      printf("%s{\"gestures\":", i ? "," : "");
      categories(&r.gestures[i]);
      printf(",\"handedness\":");
      categories(&r.handedness[i]);
      printf(",\"landmarks\":");
      landmarks(&r.hand_landmarks[i]);
      printf("}");
    }
    printf("]}");
    MpGestureRecognizerCloseResult(&r);
    MpGestureRecognizerClose(task, NULL);
  } else {
    struct MpHandLandmarkerOptions o;
    memset(&o, 0, sizeof o);
    base_options(&o.base_options, models, "hand_landmarker.task", gpu, path,
                 sizeof path);
    o.running_mode = MP_RUNNING_MODE_IMAGE;
    o.num_hands = 1;
    o.min_hand_detection_confidence = o.min_hand_presence_confidence =
        o.min_tracking_confidence = 0.5f;
    MpHandLandmarkerPtr task = NULL;
    s = MpHandLandmarkerCreate(&o, &task, &err);
    if (s) fail("hand create", s, err);
    MpHandLandmarkerResult r;
    s = MpHandLandmarkerDetectImage(task, image, NULL, &r, &err);
    if (s) fail("hand detect", s, err);
    printf("\"hand\":{\"sample\":\"thumb_up.jpg\",\"hands\":[");
    for (uint32_t i = 0; i < r.hand_landmarks_count; ++i) {
      printf("%s{\"handedness\":", i ? "," : "");
      categories(&r.handedness[i]);
      printf(",\"landmarks\":");
      landmarks(&r.hand_landmarks[i]);
      printf("}");
    }
    printf("]}");
    MpHandLandmarkerCloseResult(&r);
    MpHandLandmarkerClose(task, NULL);
  }
  MpImageFree(image);
}

static void pose(const char* models, const char* samples, int gpu) {
  char path[1024];
  char* err = NULL;
  MpImagePtr image = load(samples, "pose.jpg");
  struct MpPoseLandmarkerOptions o;
  memset(&o, 0, sizeof o);
  base_options(&o.base_options, models, "pose_landmarker_lite.task", gpu, path,
               sizeof path);
  o.running_mode = MP_RUNNING_MODE_IMAGE;
  o.num_poses = 1;
  o.min_pose_detection_confidence = o.min_pose_presence_confidence =
      o.min_tracking_confidence = 0.5f;
  MpPoseLandmarkerPtr task = NULL;
  int s = MpPoseLandmarkerCreate(&o, &task, &err);
  if (s) fail("pose create", s, err);
  MpPoseLandmarkerResult r;
  s = MpPoseLandmarkerDetectImage(task, image, NULL, &r, &err);
  if (s) fail("pose detect", s, err);
  printf("\"pose\":{\"sample\":\"pose.jpg\",\"poses\":[");
  for (uint32_t i = 0; i < r.pose_landmarks_count; ++i) {
    printf("%s", i ? "," : "");
    landmarks(&r.pose_landmarks[i]);
  }
  printf("]}");
  MpPoseLandmarkerCloseResult(&r);
  MpPoseLandmarkerClose(task, NULL);
  MpImageFree(image);
}

static void face(const char* models, const char* samples, int gpu) {
  char path[1024];
  char* err = NULL;
  MpImagePtr image = load(samples, "portrait.jpg");
  struct MpFaceDetectorOptions o;
  memset(&o, 0, sizeof o);
  base_options(&o.base_options, models, "blaze_face_short_range.tflite", gpu,
               path, sizeof path);
  o.running_mode = MP_RUNNING_MODE_IMAGE;
  o.min_detection_confidence = 0.5f;
  o.min_suppression_threshold = 0.3f;
  MpFaceDetectorPtr task = NULL;
  int s = MpFaceDetectorCreate(&o, &task, &err);
  if (s) fail("face create", s, err);
  MpFaceDetectorResult r;
  s = MpFaceDetectorDetectImage(task, image, NULL, &r, &err);
  if (s) fail("face detect", s, err);
  printf("\"face\":{\"sample\":\"portrait.jpg\",\"detections\":[");
  for (uint32_t i = 0; i < r.detections_count; ++i) {
    const struct MpDetection* d = &r.detections[i];
    printf("%s{\"box\":[%d,%d,%d,%d],\"score\":%.9g,\"keypoints\":[",
           i ? "," : "", d->bounding_box.left, d->bounding_box.top,
           d->bounding_box.right, d->bounding_box.bottom,
           d->categories_count ? d->categories[0].score : 0.0f);
    for (uint32_t k = 0; k < d->keypoints_count; ++k) {
      printf("%s[%.9g,%.9g]", k ? "," : "", d->keypoints[k].x,
             d->keypoints[k].y);
    }
    printf("]}");
  }
  printf("]}");
  MpFaceDetectorCloseResult(&r);
  MpFaceDetectorClose(task, NULL);
  MpImageFree(image);
}

int main(int argc, char** argv) {
  if (argc != 4 || (strcmp(argv[1], "cpu") && strcmp(argv[1], "gpu"))) {
    fprintf(stderr, "usage: %s <cpu|gpu> <models dir> <samples dir>\n",
            argv[0]);
    return 1;
  }
  int gpu = strcmp(argv[1], "gpu") == 0;
  // One write at exit, so nothing the library prints lands inside the JSON.
  static char buffer[1 << 20];
  setvbuf(stdout, buffer, _IOFBF, sizeof buffer);
  printf("{\"delegate\":\"%s\",", gpu ? "GPU" : "CPU");
  hand(argv[2], argv[3], gpu, 0);
  printf(",");
  hand(argv[2], argv[3], gpu, 1);
  printf(",");
  pose(argv[2], argv[3], gpu);
  printf(",");
  face(argv[2], argv[3], gpu);
  printf("}\n");
  return 0;
}
