// Sharper eye points: MediaPipe's iris_landmark model, run on each eye.
//
// Why: face_landmark.tflite draws the eyelids roughly. With the face far
// from the camera, a CLOSED eye still read EAR 0.19-0.25 on the phone, above
// the driver's threshold (0.22), so no alarm. Python's Step 6 uses
// refine_landmarks=True (the attention face model), which cannot run here
// (it needs MediaPipe's own custom TFLite ops). iris_landmark.tflite uses
// only standard ops and is what MediaPipe used to refine the eyes before
// the attention model: a 64x64 crop of one eye -> 71 eye + brow points
// (+ 5 iris points). Its first 16 points are the eye outline; we put them in
// place of the same 16 points of the 468 face points, so measurements.dart,
// the EAR and the thresholds do not change, only the points get better.
//
// Checked on a photo against MediaPipe in tool/face_check_test.dart.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'package:tflite_flutter/tflite_flutter.dart';

import 'camera_frames.dart';
import 'face_landmarker.dart' show ModelRunner, modelOptions;

const String irisLandmarkAsset = 'packages/ai_engine/assets/models/iris_landmark.tflite';
const int irisInputSize = 64;

/// The model's first 16 points (the eye outline: lower lid from the outer
/// corner, then the upper lid) in face-mesh indices. Right eye = the
/// driver's right (left side of the mirrored picture); the left eye is
/// cropped mirrored so the model sees it like a right eye.
const List<int> rightEyeOutline = [33, 7, 163, 144, 145, 153, 154, 155, 133, 246, 161, 160, 159, 158, 157, 173];
const List<int> leftEyeOutline = [263, 249, 390, 373, 374, 380, 381, 382, 362, 466, 388, 387, 386, 385, 384, 398];

/// MediaPipe's eye ROI: square, 2.3x the corner-to-corner distance.
const double eyeRoiScale = 2.3;

/// Tensor pixel -> frame pixel for the crop of one eye. [from] -> [to] is
/// the corner line, which becomes horizontal in the crop. [mirror] flips the
/// crop left-right (for the left eye).
Affine eyeCrop(Offset from, Offset to, {required bool mirror}) {
  final d = to - from;
  final angle = math.atan2(d.dy, d.dx);
  final k = d.distance * eyeRoiScale / irisInputSize;
  final ca = math.cos(angle), sa = math.sin(angle);
  final sx = mirror ? -k : k;
  final a = ca * sx, dd = sa * sx; // tensor x axis in the frame
  final b = -sa * k, e = ca * k; // tensor y axis in the frame
  final c = (from + to) / 2;
  const half = irisInputSize / 2;
  return Affine(a, b, c.dx - (a + b) * half, dd, e, c.dy - (dd + e) * half);
}

/// Model output (71 x 3, crop pixels) -> the 16 outline points in the frame.
List<Offset> eyeOutlineToFrame(Float32List raw, Affine toFrame) =>
    [for (var i = 0; i < 16; i++) toFrame.apply(raw[i * 3], raw[i * 3 + 1])];

/// Puts better eye outlines into [points] (468 face points, frame pixels).
class EyeRefiner {
  EyeRefiner._(this._it) {
    final out = _it.getOutputTensors();
    _contourAt = out.indexWhere((t) => t.shape.last == 213);
    if (_contourAt < 0) throw StateError('Unexpected iris model outputs');
  }

  static EyeRefiner fromBuffer(Uint8List model, {ModelRunner runner = ModelRunner.cpu, int threads = 2}) {
    final it = Interpreter.fromBuffer(model, options: modelOptions(runner, threads: threads));
    it.allocateTensors();
    return EyeRefiner._(it);
  }

  final Interpreter _it;
  late final int _contourAt;
  final Float32List _input = Float32List(irisInputSize * irisInputSize * 3);

  double lastMs = 0;

  /// Speed: the model runs on ONE eye per frame, taking turns (measured on
  /// the phone: both eyes every frame cost ~24 ms and pulled the face down
  /// to 14 FPS). The other eye keeps its outline from the frame before,
  /// moved with the eye corners, so it is at most one frame (~60 ms) old;
  /// the alarm needs 2 s of closed eyes, so this does not change it.
  bool everyOtherFrame = true;

  List<Offset>? _right, _left; // last outlines from the model
  Offset _rightAt = Offset.zero, _leftAt = Offset.zero; // eye centers then
  bool _rightTurn = true;

  /// Forget the last outlines (the face was lost).
  void reset() => _right = _left = null;

  /// Returns a copy of [points] with both eye outlines from the iris model.
  List<Offset> refine(CameraFrame frame, List<Offset> points) {
    final sw = Stopwatch()..start();
    final out = List<Offset>.of(points);
    final rc = (points[33] + points[133]) / 2, lc = (points[362] + points[263]) / 2;
    final both = !everyOtherFrame || _right == null || _left == null;
    if (both || _rightTurn) {
      _right = _one(frame, points[33], points[133], false);
      _rightAt = rc;
    }
    if (both || !_rightTurn) {
      _left = _one(frame, points[362], points[263], true);
      _leftAt = lc;
    }
    _rightTurn = !_rightTurn;
    _put(out, rightEyeOutline, _right!, rc - _rightAt);
    _put(out, leftEyeOutline, _left!, lc - _leftAt);
    lastMs = sw.elapsedMicroseconds / 1000;
    return out;
  }

  static void _put(List<Offset> out, List<int> ids, List<Offset> pts, Offset shift) {
    for (var i = 0; i < 16; i++) {
      out[ids[i]] = pts[i] + shift;
    }
  }

  List<Offset> _one(CameraFrame frame, Offset from, Offset to, bool mirror) {
    final m = eyeCrop(from, to, mirror: mirror);
    // The iris model takes -1..1 (checked: closer to MediaPipe's refined
    // points than 0..1, tool/face_check_test.dart).
    frame.fillTensor(_input, irisInputSize, m, lo: -1, hi: 1);
    _it.getInputTensor(0).data = _input.buffer.asUint8List();
    _it.invoke();
    final t = _it.getOutputTensor(_contourAt).data;
    final raw = t.buffer.asFloat32List(t.offsetInBytes, t.lengthInBytes ~/ 4);
    return eyeOutlineToFrame(raw, m);
  }

  void close() => _it.close();
}
