// The phone model: Step 7's default, MediaPipe's EfficientDet-Lite0 (COCO,
// class "cell phone"), used exactly like Python's PhoneObjectDetector:
//   ObjectDetector(category_allowlist=["cell phone"], score_threshold=0.1,
//                  max_results=1)
// -> score of the most certain phone (0 if none) + its box.
//
// This .tflite has NO post-processing inside:
//   input  1 x 320 x 320 x 3 float, -1..1 (metadata: mean 127.5, std 127.5),
//          the WHOLE frame squeezed into the square (no letterbox)
//   output 1 x 19206 x 90 class scores (already 0..1, no sigmoid)
//   output 1 x 19206 x 4  raw boxes (y, x, h, w) relative to the anchors
// The anchors and the decoding rule come from the model's own metadata
// (DETECTOR_METADATA: x/y/w/h scale 1, exp on the size). ssdAnchors() makes
// the same 19206 anchors from a formula; tool/phone_check_test.dart compares
// the whole thing with MediaPipe.
//
// With max_results=1, NMS never changes the answer: the box with the top
// score always survives it. So we only look for the best anchor.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:tflite_flutter/tflite_flutter.dart';

import 'camera_frames.dart';
import 'face_landmarker.dart' show ModelRunner, modelOptions;

const String phoneDetectorAsset = 'packages/ai_engine/assets/models/efficientdet_lite0.tflite';
const int phoneInputSize = 320;

/// Index of "cell phone" in the model's labels.txt (0-based).
const int cellPhoneLabel = 76;
const int phoneClasses = 90;
const int phoneAnchorCount = 19206;

/// Python: score_threshold=0.1. Below it the phone score is 0.
const double phoneMinScore = 0.1;

/// One anchor box, 0..1 of the input square.
class SsdAnchor {
  const SsdAnchor(this.x, this.y, this.w, this.h);
  final double x, y, w, h;
}

/// The model's 19206 anchors: feature levels 3..7 (strides 8..128 ->
/// 40, 20, 10, 5, 3 cells), row by row, 9 per cell = 3 sizes x 3 shapes.
/// Size = 3 cells * 2^(0, 1/3, 2/3); shapes 1:1, 2:1 (wide), 1:2 (tall).
List<SsdAnchor> ssdAnchors() {
  final out = <SsdAnchor>[];
  for (var level = 3; level <= 7; level++) {
    final cells = (phoneInputSize / (1 << level)).ceil();
    for (var y = 0; y < cells; y++) {
      for (var x = 0; x < cells; x++) {
        for (var octave = 0; octave < 3; octave++) {
          final size = 3.0 / cells * math.pow(2, octave / 3);
          for (final aspect in const [1.0, 2.0, 0.5]) {
            final r = math.sqrt(aspect);
            out.add(SsdAnchor((x + 0.5) / cells, (y + 0.5) / cells, size * r, size / r));
          }
        }
      }
    }
  }
  return out;
}

/// The best box of one class.
class PhoneDetection {
  const PhoneDetection(this.score, this.box);
  final double score;

  /// In 0..1 of the input square until [mapped].
  final Rect box;

  /// Box in frame pixels. [toFrame] maps TENSOR pixels to frame pixels.
  PhoneDetection mapped(Affine toFrame) {
    const s = phoneInputSize;
    final a = toFrame.apply(box.left * s, box.top * s);
    final b = toFrame.apply(box.right * s, box.bottom * s);
    return PhoneDetection(score, Rect.fromPoints(a, b));
  }
}

/// Model outputs -> the most certain box of [label] with score >= [minScore],
/// or null. [scores]: 19206 x 90, [boxes]: 19206 x 4 (y, x, h, w).
PhoneDetection? decodeBest(Float32List scores, Float32List boxes, List<SsdAnchor> anchors,
    {int label = cellPhoneLabel, double minScore = phoneMinScore}) {
  var best = -1;
  var bestScore = minScore;
  for (var i = 0; i < anchors.length; i++) {
    final s = scores[i * phoneClasses + label];
    if (s >= bestScore) {
      bestScore = s;
      best = i;
    }
  }
  if (best < 0) return null;
  final a = anchors[best];
  final r = best * 4;
  final cy = boxes[r] * a.h + a.y;
  final cx = boxes[r + 1] * a.w + a.x;
  final h = math.exp(boxes[r + 2]) * a.h;
  final w = math.exp(boxes[r + 3]) * a.w;
  return PhoneDetection(bestScore, Rect.fromLTRB(cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2));
}

/// How the camera frame is fed into the 320 x 320 phone model.
///
/// The phone's camera frame is portrait (720 x 1280). [stretch] squeezes it
/// 2.25x across and 4x down, like MediaPipe does with any frame; Python ran
/// on a landscape 640 x 480 webcam, squeezed much less.
enum PhoneView {
  /// The whole frame squeezed into the square (MediaPipe, Python).
  stretch,

  /// The whole frame, aspect ratio kept, black bars on the sides.
  letterbox,

  /// A width x width square from the middle of the frame (where the face
  /// and the hands usually are): the phone is bigger and not squeezed.
  square;

  /// Tensor pixel -> frame pixel.
  Affine affine(int w, int h, int tensorSize) => switch (this) {
        PhoneView.stretch => Affine.stretch(w, h, tensorSize),
        PhoneView.letterbox => Affine.letterbox(w, h, tensorSize),
        PhoneView.square => Affine.rotatedCrop(
            Offset(w / 2, h / 2), math.min(w, h).toDouble(), 0, tensorSize),
      };
}

class PhoneDetector {
  PhoneDetector._(this._interpreter) {
    // Find the outputs by shape, not by position.
    final out = _interpreter.getOutputTensors();
    _scoresAt = out.indexWhere((t) => t.shape.last == phoneClasses);
    _boxesAt = out.indexWhere((t) => t.shape.last == 4);
    if (_scoresAt < 0 || _boxesAt < 0) {
      throw StateError('Unexpected phone model outputs: ${[for (final t in out) t.shape]}');
    }
  }

  static Future<PhoneDetector> create({ModelRunner runner = ModelRunner.cpu}) async {
    final it = await Interpreter.fromAsset(phoneDetectorAsset, options: modelOptions(runner));
    it.allocateTensors();
    return PhoneDetector._(it);
  }

  /// From the model file's bytes (in a background isolate there is no
  /// asset bundle).
  static PhoneDetector fromBuffer(Uint8List model,
      {ModelRunner runner = ModelRunner.cpu, int threads = 4}) {
    final it = Interpreter.fromBuffer(model, options: modelOptions(runner, threads: threads));
    it.allocateTensors();
    return PhoneDetector._(it);
  }

  final Interpreter _interpreter;
  late final int _scoresAt, _boxesAt;
  final Float32List _input = Float32List(phoneInputSize * phoneInputSize * 3);
  final List<SsdAnchor> _anchors = ssdAnchors();

  double lastPrepareMs = 0, lastModelMs = 0;

  /// How the frame goes into the model: one view per call, in turn.
  /// CameraFrameSource keeps the best of the latest answer of each view.
  List<PhoneView> views = const [PhoneView.stretch];

  /// The view used by the last [detect].
  PhoneView lastView = PhoneView.stretch;
  int _calls = 0;

  /// The phone in [frame] (box in frame pixels), or null when the best
  /// "cell phone" score is below 0.1 (then the phone score is 0).
  PhoneDetection? detect(CameraFrame frame) {
    final sw = Stopwatch()..start();
    final v = views[_calls++ % views.length];
    lastView = v;
    final toFrame = v.affine(frame.width, frame.height, phoneInputSize);
    frame.fillTensor(_input, phoneInputSize, toFrame, lo: -1, hi: 1);
    lastPrepareMs = sw.elapsedMicroseconds / 1000;
    sw.reset();
    _interpreter.getInputTensor(0).data = _input.buffer.asUint8List();
    _interpreter.invoke();
    final found = decodeBest(_floats(_interpreter.getOutputTensor(_scoresAt)),
        _floats(_interpreter.getOutputTensor(_boxesAt)), _anchors);
    lastModelMs = sw.elapsedMicroseconds / 1000;
    return found?.mapped(toFrame);
  }

  void close() => _interpreter.close();
}

Float32List _floats(Tensor t) {
  final d = t.data;
  return d.buffer.asFloat32List(d.offsetInBytes, d.lengthInBytes ~/ 4);
}
