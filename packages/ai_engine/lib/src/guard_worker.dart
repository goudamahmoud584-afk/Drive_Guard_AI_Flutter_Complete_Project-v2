// The models in background isolates (ON_DEVICE_ENGINE.md part 2), so the
// UI never waits for them. The interpreters are loaded once per trip.
// CameraFrameSource uses TWO workers that run at the same time on different
// cores: one with the face models (every frame it can take), one with the
// phone model (slower: ~130 ms on a mid-range phone, so in the same worker
// it would pull the face down to ~9 FPS). Each one gets one frame at a time;
// camera frames that come while a worker is busy are not sent to it.
//
// Main isolate                         Worker isolate(s)
//   CameraImage -> WorkerFrame (copy)  ->  CameraFrame -> FaceLandmarker
//                                                     and/or PhoneDetector
//   FrameResult  <- WorkerResult       <-
import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'camera_frames.dart';
import 'eye_refiner.dart' show irisLandmarkAsset;
import 'face_landmarker.dart';
import 'phone_detector.dart';

/// One camera frame, copied so it can go to the worker.
class WorkerFrame {
  WorkerFrame._(this.rawWidth, this.rawHeight, this.bgra, this.planes, this.rowStrides,
      this.uvPixelStride, this.rotation, this.mirror, this.runPhone);

  /// Copies the planes of [image] (the camera reuses its buffers).
  factory WorkerFrame.fromCameraImage(CameraImage image,
      {required int rotation, required bool mirror, required bool runPhone}) {
    final p = image.planes;
    final bgra = image.format.group == ImageFormatGroup.bgra8888 || p.length == 1;
    final used = bgra ? p.sublist(0, 1) : p.sublist(0, 3);
    return WorkerFrame._(
      image.width,
      image.height,
      bgra,
      [for (final plane in used) TransferableTypedData.fromList([plane.bytes])],
      [for (final plane in used) plane.bytesPerRow],
      bgra ? 0 : (p[1].bytesPerPixel ?? 1),
      rotation,
      mirror,
      runPhone,
    );
  }

  final int rawWidth, rawHeight;
  final bool bgra;
  final List<TransferableTypedData> planes;
  final List<int> rowStrides;
  final int uvPixelStride;
  final int rotation;
  final bool mirror;
  final bool runPhone;

  /// Only in the worker, and only once (the planes are moved, not copied).
  CameraFrame open() {
    final bytes = [for (final t in planes) t.materialize().asUint8List()];
    if (bgra) {
      return CameraFrame.bgra(
          rawWidth: rawWidth,
          rawHeight: rawHeight,
          bytes: bytes[0],
          rowStride: rowStrides[0],
          rotation: rotation,
          mirror: mirror);
    }
    return CameraFrame.yuv420(
      rawWidth: rawWidth,
      rawHeight: rawHeight,
      y: bytes[0],
      u: bytes[1],
      v: bytes[2],
      yRowStride: rowStrides[0],
      uvRowStride: rowStrides[1],
      uvPixelStride: uvPixelStride,
      rotation: rotation,
      mirror: mirror,
    );
  }
}

/// What the worker found in one frame, plus timings for the debug screen.
class WorkerResult {
  const WorkerResult({
    required this.width,
    required this.height,
    this.landmarks,
    this.faceScore,
    this.phoneScore,
    this.phoneBox,
    this.phoneView,
    this.prepareMs = 0,
    this.detectorMs = 0,
    this.landmarkMs = 0,
    this.eyesMs = 0,
    this.phoneMs = 0,
    this.totalMs = 0,
    this.ranDetector = false,
    this.error,
  });

  /// Upright frame size (FrameResult.width / height).
  final int width, height;

  /// 468 x (x, y) in pixels, or null = no face.
  final Float32List? landmarks;
  final double? faceScore;

  /// null = the phone model did not run on this frame.
  final double? phoneScore;
  final Rect? phoneBox;

  /// How the frame went into the phone model (null = it did not run).
  final PhoneView? phoneView;

  final double prepareMs, detectorMs, landmarkMs, eyesMs, phoneMs, totalMs;
  final bool ranDetector;

  /// Set when the models threw on this frame.
  final String? error;

  List<Offset>? get points {
    final l = landmarks;
    if (l == null) return null;
    return [for (var i = 0; i < l.length ~/ 2; i++) Offset(l[2 * i], l[2 * i + 1])];
  }
}

/// The models, run on one frame. Plain Dart (no isolate): the worker uses it,
/// and so can a test.
class FrameProcessor {
  FrameProcessor(this.face, this.phone);
  final FaceLandmarker? face;
  final PhoneDetector? phone;

  WorkerResult process(CameraFrame frame, {required bool runPhone}) {
    final sw = Stopwatch()..start();
    final face = this.face;
    final found = face?.process(frame);
    double? phoneScore;
    Rect? phoneBox;
    PhoneView? phoneView;
    var phoneMs = 0.0;
    final ph = phone;
    if (runPhone && ph != null) {
      final d = ph.detect(frame);
      phoneScore = d?.score ?? 0.0; // Python: 0 when nothing above 0.1
      phoneBox = d?.box;
      phoneView = ph.lastView;
      phoneMs = ph.lastPrepareMs + ph.lastModelMs;
    }
    Float32List? pts;
    if (found != null) {
      pts = Float32List(found.landmarks.length * 2);
      for (var i = 0; i < found.landmarks.length; i++) {
        pts[2 * i] = found.landmarks[i].dx;
        pts[2 * i + 1] = found.landmarks[i].dy;
      }
    }
    return WorkerResult(
      width: frame.width,
      height: frame.height,
      landmarks: pts,
      faceScore: found?.score,
      phoneScore: phoneScore,
      phoneBox: phoneBox,
      phoneView: phoneView,
      prepareMs: face?.lastPrepareMs ?? 0,
      detectorMs: face?.lastDetectorMs ?? 0,
      landmarkMs: face?.lastLandmarkMs ?? 0,
      eyesMs: face?.lastEyesMs ?? 0,
      phoneMs: phoneMs,
      totalMs: sw.elapsedMicroseconds / 1000,
      ranDetector: face?.lastRanDetector ?? false,
    );
  }

  void close() {
    face?.close();
    phone?.close();
  }
}

class _Start {
  const _Start(this.reply, this.detector, this.landmark, this.iris, this.phone, this.runner, this.threads,
      this.phoneViews);
  final TransferableTypedData? iris;

  /// PhoneDetector.views.
  final List<PhoneView> phoneViews;
  final int threads;
  final SendPort reply;
  final TransferableTypedData? detector, landmark, phone;
  final ModelRunner runner;
}

/// The background isolate with the models.
class GuardWorker {
  GuardWorker._(this._isolate, this._send, this._replies) {
    _replies.listen(_onReply);
  }

  /// Loads the model files and starts the isolate with the face models
  /// ([withFace]) and/or the phone model ([withPhone]).
  static Future<GuardWorker> spawn(
      {ModelRunner runner = ModelRunner.cpu,
      bool withFace = true,
      bool withPhone = true,
      int threads = 4,
      bool sharpEyes = true,
      List<PhoneView> phoneViews = const [PhoneView.stretch]}) async {
    Future<TransferableTypedData> load(String asset) async {
      final data = await rootBundle.load(asset);
      return TransferableTypedData.fromList([data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)]);
    }

    final detector = withFace ? await load(faceDetectorAsset) : null;
    final landmark = withFace ? await load(faceLandmarkAsset) : null;
    final iris = withFace && sharpEyes ? await load(irisLandmarkAsset) : null;
    final phone = withPhone ? await load(phoneDetectorAsset) : null;
    final replies = ReceivePort();
    final errors = ReceivePort();
    final isolate = await Isolate.spawn(
      _main,
      _Start(replies.sendPort, detector, landmark, iris, phone, runner, threads, phoneViews),
      onError: errors.sendPort,
      debugName: 'guard_worker',
    );
    final stream = replies.asBroadcastStream();
    // First message: the worker's SendPort, or the error that stopped it.
    final first = await Future.any([
      stream.first,
      errors.first.then((e) => 'worker failed: $e'),
    ]);
    errors.close();
    if (first is! SendPort) {
      isolate.kill(priority: Isolate.immediate);
      replies.close();
      throw StateError('$first');
    }
    return GuardWorker._(isolate, first, stream);
  }

  final Isolate _isolate;
  final SendPort _send;
  final Stream<dynamic> _replies;
  final Map<int, Completer<WorkerResult>> _waiting = {};
  int _nextId = 0;
  bool _closed = false;

  bool get isClosed => _closed;

  /// Runs the models on [frame]. One frame at a time is enough: the caller
  /// drops camera frames while a result is still pending.
  Future<WorkerResult> process(WorkerFrame frame) {
    if (_closed) return Future.error(StateError('worker closed'));
    final id = _nextId++;
    final c = Completer<WorkerResult>();
    _waiting[id] = c;
    _send.send((id, frame));
    return c.future;
  }

  void _onReply(dynamic msg) {
    if (msg is (int, WorkerResult)) {
      _waiting.remove(msg.$1)?.complete(msg.$2);
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _send.send(null);
    _isolate.kill(priority: Isolate.beforeNextEvent);
    for (final c in _waiting.values) {
      c.completeError(StateError('worker closed'));
    }
    _waiting.clear();
  }

  static void _main(_Start start) {
    final inbox = ReceivePort();
    final FrameProcessor proc;
    try {
      proc = FrameProcessor(
        start.detector == null
            ? null
            : FaceLandmarker.fromBuffers(start.detector!.materialize().asUint8List(),
                start.landmark!.materialize().asUint8List(),
                iris: start.iris?.materialize().asUint8List(),
                runner: start.runner, threads: start.threads),
        start.phone == null
            ? null
            : (PhoneDetector.fromBuffer(start.phone!.materialize().asUint8List(),
                runner: start.runner, threads: start.threads)
              ..views = start.phoneViews),
      );
    } catch (e) {
      start.reply.send('could not load the models: $e');
      inbox.close();
      return;
    }
    start.reply.send(inbox.sendPort);
    inbox.listen((msg) {
      if (msg == null) {
        proc.close();
        inbox.close();
        return;
      }
      final (id, frame) = msg as (int, WorkerFrame);
      WorkerResult result;
      try {
        final f = frame.open();
        result = proc.process(f, runPhone: frame.runPhone);
      } catch (e) {
        result = WorkerResult(width: 0, height: 0, error: '$e');
      }
      start.reply.send((id, result));
    });
  }
}
