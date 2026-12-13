/// Drive Guard AI engine: on-device drowsiness and phone-use detection.
///
/// The app imports only this file:
///   import 'package:ai_engine/ai_engine.dart';
///
/// Plan: docs/ON_DEVICE_ENGINE.md. Who does what: docs/TEAM_SPLIT.md.
library;

export 'src/frame_result.dart';
export 'src/frame_source.dart';
export 'src/guard_state.dart';

// "The eyes" (person 1): camera + models.
export 'src/camera_frames.dart' show CameraFrame, Affine;
export 'src/face_debug_screen.dart' show FaceDebugScreen;
export 'src/face_landmarker.dart' show FaceLandmarker, FaceLandmarkResult, FaceRoi, ModelRunner;
export 'src/phone_detector.dart' show PhoneDetector;
