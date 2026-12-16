// Google's own outputs for Hand Landmarker, Gesture Recognizer, Pose
// Landmarker and Face Detector on an Android device or emulator, or on a
// Linux host, through Google's C API alone (no Dart, no package code), on the
// CPU or the GPU. The Android GPU references in test/fixtures/android_gpu/
// come from it; see prepare_android_gpu_reference.sh and that folder's
// README. On Linux, tool/prepare_gpu_reference.py --c-api-tasks builds and
// runs it for test/linux_c_api_gpu_test.dart, with `pose-masks`.
//
// usage: android_gpu_reference <cpu|gpu> <models dir> <samples dir> [pose-masks]
// Prints one JSON object on stdout. The images are decoded by Google's own
// loader (MpImageCreateFromFile), as VisionImage.fromFile does. `pose-masks`
// adds "pose_masks": Pose Landmarker again with its segmentation masks, each
// mask as its size, minimum, maximum, mean and the samples the package's
// suites take (every 17th row, every 19th column), and, on Linux, Holistic
// Landmarker with its blendshapes and pose mask ("holistic" on the portrait,
// "holistic_pose" on pose.jpg) and Image Embedder on the portrait
// ("embedder", floats; "embedder_quantized", L2-normalized bytes). The
// Android references were made without it and leave it out.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "vision/core/image.h"
#include "vision/face_detector/face_detector.h"
#include "vision/gesture_recognizer/gesture_recognizer.h"
#include "vision/hand_landmarker/hand_landmarker.h"
#include "vision/holistic_landmarker/holistic_landmarker.h"
#include "vision/image_embedder/image_embedder.h"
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

// One float32 confidence per pixel, as the API promises on every delegate.
static void mask(MpImagePtr image) {
  int width = MpImageGetWidth(image);
  int height = MpImageGetHeight(image);
  if (width < 1 || height < 1 || MpImageGetChannels(image) != 1 ||
      MpImageGetByteDepth(image) != 4) {
    fprintf(stderr,
            "android_gpu_reference: pose mask is %dx%d, %d channels of %d "
            "bytes, not one float32 channel\n",
            width, height, MpImageGetChannels(image),
            MpImageGetByteDepth(image));
    exit(2);
  }
  const float* data = NULL;
  char* err = NULL;
  int s = MpImageDataFloat32(image, &data, &err);
  if (s) fail("pose mask data", s, err);
  float minimum = data[0];
  float maximum = data[0];
  double sum = 0;
  for (long i = 0; i < (long)width * height; ++i) {
    if (data[i] < minimum) minimum = data[i];
    if (data[i] > maximum) maximum = data[i];
    sum += data[i];
  }
  printf("{\"width\":%d,\"height\":%d,\"minimum\":%.9g,\"maximum\":%.9g,"
         "\"mean\":%.17g,\"samples\":[",
         width, height, minimum, maximum, sum / ((double)width * height));
  for (int y = 0; y < height; y += 17) {
    for (int x = 0; x < width; x += 19) {
      printf("%s%.9g", (x || y) ? "," : "", data[(long)y * width + x]);
    }
  }
  printf("]}");
}

static void pose(const char* models, const char* samples, int gpu, int masks) {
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
  o.output_segmentation_masks = masks;
  MpPoseLandmarkerPtr task = NULL;
  int s = MpPoseLandmarkerCreate(&o, &task, &err);
  if (s) fail("pose create", s, err);
  MpPoseLandmarkerResult r;
  s = MpPoseLandmarkerDetectImage(task, image, NULL, &r, &err);
  if (s) fail("pose detect", s, err);
  printf("\"%s\":{\"sample\":\"pose.jpg\",\"poses\":[",
         masks ? "pose_masks" : "pose");
  for (uint32_t i = 0; i < r.pose_landmarks_count; ++i) {
    printf("%s", i ? "," : "");
    landmarks(&r.pose_landmarks[i]);
  }
  printf("]");
  if (masks) {
    printf(",\"masks\":[");
    for (uint32_t i = 0; i < r.segmentation_masks_count; ++i) {
      printf("%s", i ? "," : "");
      mask(r.segmentation_masks[i]);
    }
    printf("]");
  }
  printf("}");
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

#ifndef __ANDROID__
// Linux only: the Android references leave these two tasks out.
// Holistic Landmarker with the package's default options, its face
// blendshapes and its pose mask, a new task for each image: Google's IMAGE
// mode carried state from one call to the next in 1.0.0 and 1.0.1 (UP-013 in
// upstream-issues.md, in git history at 44b99b6).
static void holistic_case(const char* models, const char* samples, int gpu,
                          const char* sample) {
  char path[1024];
  char* err = NULL;
  MpImagePtr image = load(samples, sample);
  struct MpHolisticLandmarkerOptions o;
  memset(&o, 0, sizeof o);
  base_options(&o.base_options, models, "holistic_landmarker.task", gpu, path,
               sizeof path);
  o.running_mode = MP_RUNNING_MODE_IMAGE;
  o.min_face_detection_confidence = o.min_face_presence_confidence =
      o.min_hand_landmarks_confidence = o.min_pose_detection_confidence =
          o.min_pose_presence_confidence = 0.5f;
  o.min_face_suppression_threshold = o.min_pose_suppression_threshold = 0.3f;
  o.output_face_blendshapes = true;
  o.output_pose_segmentation_masks = true;
  MpHolisticLandmarkerPtr task = NULL;
  int s = MpHolisticLandmarkerCreate(&o, &task, &err);
  if (s) fail("holistic create", s, err);
  MpHolisticLandmarkerResult r;
  s = MpHolisticLandmarkerDetectImage(task, image, NULL, &r, &err);
  if (s) fail("holistic detect", s, err);
  printf("{\"sample\":\"%s\",\"face\":", sample);
  landmarks(&r.face_landmarks);
  printf(",\"pose\":");
  landmarks(&r.pose_landmarks);
  printf(",\"left_hand\":");
  landmarks(&r.left_hand_landmarks);
  printf(",\"right_hand\":");
  landmarks(&r.right_hand_landmarks);
  printf(",\"blendshapes\":");
  categories(&r.face_blendshapes);
  printf(",\"mask\":");
  if (r.pose_segmentation_mask) {
    mask(r.pose_segmentation_mask);
  } else {
    printf("null");
  }
  printf("}");
  MpHolisticLandmarkerCloseResult(&r);
  MpHolisticLandmarkerClose(task, NULL);
  MpImageFree(image);
}

static void holistic(const char* models, const char* samples, int gpu) {
  printf("\"holistic\":");
  holistic_case(models, samples, gpu, "portrait.jpg");
  printf(",\"holistic_pose\":");
  holistic_case(models, samples, gpu, "pose.jpg");
}

// Image Embedder on the portrait: floats as the model gives them, and
// L2-normalized and quantized to bytes (printed unsigned, as Dart reads them).
static void embedder_case(const char* models, const char* samples, int gpu,
                          int quantize) {
  char path[1024];
  char* err = NULL;
  MpImagePtr image = load(samples, "portrait.jpg");
  struct MpImageEmbedderOptions o;
  memset(&o, 0, sizeof o);
  base_options(&o.base_options, models, "mobilenet_v3_small.tflite", gpu,
               path, sizeof path);
  o.running_mode = MP_RUNNING_MODE_IMAGE;
  o.embedder_options.l2_normalize = quantize;
  o.embedder_options.quantize = quantize;
  MpImageEmbedderPtr task = NULL;
  int s = MpImageEmbedderCreate(&o, &task, &err);
  if (s) fail("embedder create", s, err);
  ImageEmbedderResult r;
  s = MpImageEmbedderEmbedImage(task, image, NULL, &r, &err);
  if (s) fail("embedder embed", s, err);
  printf("{\"sample\":\"portrait.jpg\",\"quantize\":%s,\"embeddings\":[",
         quantize ? "true" : "false");
  for (uint32_t i = 0; i < r.embeddings_count; ++i) {
    const struct MpEmbedding* e = &r.embeddings[i];
    printf("%s[", i ? "," : "");
    for (uint32_t k = 0; k < e->values_count; ++k) {
      if (e->float_embedding) {
        printf("%s%.9g", k ? "," : "", e->float_embedding[k]);
      } else {
        printf("%s%u", k ? "," : "",
               (unsigned)(unsigned char)e->quantized_embedding[k]);
      }
    }
    printf("]");
  }
  printf("]}");
  MpImageEmbedderCloseResult(&r);
  MpImageEmbedderClose(task, NULL);
  MpImageFree(image);
}

static void embedder(const char* models, const char* samples, int gpu) {
  printf("\"embedder\":");
  embedder_case(models, samples, gpu, 0);
  printf(",\"embedder_quantized\":");
  embedder_case(models, samples, gpu, 1);
}
#endif  // __ANDROID__

int main(int argc, char** argv) {
  int masks = argc == 5 && strcmp(argv[4], "pose-masks") == 0;
  if ((argc != 4 && !masks) ||
      (strcmp(argv[1], "cpu") && strcmp(argv[1], "gpu"))) {
    fprintf(stderr,
            "usage: %s <cpu|gpu> <models dir> <samples dir> [pose-masks]\n",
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
  pose(argv[2], argv[3], gpu, 0);
  printf(",");
  face(argv[2], argv[3], gpu);
  if (masks) {
    printf(",");
    pose(argv[2], argv[3], gpu, 1);
#ifndef __ANDROID__
    printf(",");
    holistic(argv[2], argv[3], gpu);
    printf(",");
    embedder(argv[2], argv[3], gpu);
#endif
  }
  printf("}\n");
  return 0;
}
