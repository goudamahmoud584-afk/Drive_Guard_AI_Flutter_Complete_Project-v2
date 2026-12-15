// The real "eyes": front camera -> worker isolates (face + phone models) ->
// one FrameResult per processed frame. GuardBrain takes it in place of
// FakeFrameSource (both implement FrameSource).
//
// Two workers run at the same time (guard_worker.dart): the face one takes
// every camera frame it can, the phone one (slower) takes a frame whenever
// it is free. A phone answer is put on the next face frame
// (FrameResult.phoneScore); the other frames have phoneScore = null, like
// Python's PHONE_EVERY_N_FRAMES. PhoneLogic works in seconds, not frames,
// so it does not matter how often the phone model answers.
//
// It OWNS the app's only CameraController ([controller]): Android cannot
// open the camera twice, so the calibration and trip screens show
// CameraPreview(source.controller!) instead of opening their own.
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:ui' show Rect;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import 'face_landmarker.dart' show ModelRunner;
import 'frame_result.dart';
import 'frame_source.dart';
import 'guard_worker.dart';
import 'phone_detector.dart' show PhoneView;

/// Speed numbers for the debug screen, updated after every processed frame.
@immutable
class FrameStats {
  const FrameStats({
    required this.fps,
    required this.phoneFps,
    required this.cameraFps,
    required this.processed,
    required this.dropped,
    required this.last,
    required this.lastPhoneMs,
    this.lastPhoneView,
    this.lastPhoneRaw,
    required this.rotation,
    required this.mirror,
    required this.runner,
  });

  /// Face frames / phone answers in the last second / frames the camera sent.
  final int fps, phoneFps, cameraFps;

  /// Face frames processed / camera frames the face worker had no time for.
  final int processed, dropped;

  /// Timings and raw output of the last face frame.
  final WorkerResult last;

  /// How long the phone model took on its last frame (prepare + model).
  final double lastPhoneMs;

  /// How the frame went into the phone model for the phone answer on this
  /// face frame (null = no phone answer on it).
  final PhoneView? lastPhoneView;

  /// That answer's own score (FrameResult.phoneScore is the best of the
  /// latest answer of each view).
  final double? lastPhoneRaw;
  final int rotation;
  final bool mirror;
  final ModelRunner runner;
}

class CameraFrameSource implements FrameSource {
  CameraFrameSource({
    this.runner = ModelRunner.cpu,
    this.withPhone = true,
    this.resolution = ResolutionPreset.high,
    this.faceThreads = 2,
    this.phoneThreads = 1,
    this.sharpEyes = true,
    this.phoneViews = defaultPhoneViews,
  });

  /// How the frame goes into the phone model, one view per phone frame in
  /// turn. The phone score is the best of the latest answer of each view
  /// (not older than [phoneViewMaxAgeMs]).
  ///
  /// Default letterbox + square, measured on a realme RMX3741 (portrait
  /// 720x1280 frame, phone on a stand): with stretch (MediaPipe / Python)
  /// a phone held at the chest scored 0.01 and in front of the face 0.16;
  /// with the best of letterbox + square 0.23 and 0.33, and no phone /
  /// an empty hand still about 0.0. With PhoneLogic's 0.30 threshold that
  /// caught the phone at the face, the ear and the chest, and nothing else.
  final List<PhoneView> phoneViews;
  static const defaultPhoneViews = [PhoneView.letterbox, PhoneView.square];
  static const phoneViewMaxAgeMs = 1000;

  /// Eye points from the iris model (eye_refiner.dart): a closed eye far
  /// from the camera is seen. false = the face model's own eye points.
  final bool sharpEyes;

  /// CPU threads of each worker. The two workers run at the same time, so
  /// together they should not ask for more cores than the phone has fast
  /// ones. Measured on a realme RMX3741 (Dimensity, 2 fast cores), release
  /// build, debug screen: 4+2 threads = 16 FPS (the workers slow each other
  /// down), 2+1 = 21 FPS with the phone model answering 5 times a second.
  final int faceThreads, phoneThreads;

  /// CPU or GPU delegate for the models. Keep CPU: the GPU delegate fails in
  /// a Dart isolate ("GpuDelegate must run on the same thread where it was
  /// initialized": an isolate can move between threads). Tried on the phone.
  final ModelRunner runner;
  final bool withPhone;
  final ResolutionPreset resolution;

  CameraController? _controller;
  GuardWorker? _face, _phone;
  StreamController<FrameResult> _frames = StreamController<FrameResult>.broadcast();
  final Stopwatch _clock = Stopwatch();

  /// Timings for the debug screen (null until the first frame).
  final ValueNotifier<FrameStats?> stats = ValueNotifier(null);

  /// Set when the camera or the models could not start.
  final ValueNotifier<String?> error = ValueNotifier(null);

  /// Clockwise degrees that make the image upright, and the mirror (front
  /// camera). Set from the camera in [start]; the debug screen can change them.
  int rotation = 0;
  bool mirror = true;

  bool _faceBusy = false, _phoneBusy = false;
  bool _starting = false;

  /// A phone answer not yet put on a face frame.
  ({double score, Rect? box, PhoneView? view, double raw})? _phoneAnswer;

  /// The latest answer of each view: (time ms, score, box).
  final Map<PhoneView, (int, double, Rect?)> _byView = {};
  double _lastPhoneMs = 0;

  /// Goes up on every stop(), so a start() that is still opening the camera
  /// (and answers from closed workers) know they are too late.
  int _generation = 0;
  int _processed = 0, _dropped = 0;
  final List<int> _arrivedAt = [], _processedAt = [], _phoneAt = [];

  @override
  CameraController? get controller => _controller;

  @override
  Stream<FrameResult> get frames => _frames.stream;

  bool get isRunning => _controller != null;

  @override
  Future<void> start() async {
    if (_controller != null || _starting) return;
    _starting = true;
    final gen = _generation;
    error.value = null;
    try {
      if (_frames.isClosed) _frames = StreamController<FrameResult>.broadcast();
      final cams = await availableCameras();
      if (cams.isEmpty) throw StateError('No camera on this phone');
      final cam = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => cams.first);
      rotation = cam.sensorOrientation;
      mirror = cam.lensDirection == CameraLensDirection.front;

      final workers = await Future.wait([
        GuardWorker.spawn(
            runner: runner, withPhone: false, threads: faceThreads, sharpEyes: sharpEyes),
        if (withPhone)
          GuardWorker.spawn(
              runner: runner, withFace: false, threads: phoneThreads, phoneViews: phoneViews),
      ]);
      if (gen != _generation) {
        for (final w in workers) {
          w.close();
        }
        return;
      }
      _face = workers[0];
      _phone = withPhone ? workers[1] : null;
      final c = CameraController(
        cam,
        resolution,
        enableAudio: false,
        imageFormatGroup: Platform.isIOS ? ImageFormatGroup.bgra8888 : ImageFormatGroup.yuv420,
      );
      await c.initialize();
      if (gen != _generation) {
        await c.dispose();
        return;
      }
      _clock
        ..reset()
        ..start();
      _processed = _dropped = 0;
      _phoneAnswer = null;
      _byView.clear();
      _controller = c;
      await c.startImageStream(_onImage);
    } catch (e) {
      error.value = '$e';
      _closeWorkers();
      rethrow;
    } finally {
      _starting = false;
    }
  }

  void _onImage(CameraImage image) {
    final now = _clock.elapsedMilliseconds;
    _arrivedAt.add(now);
    _trim(_arrivedAt, now);
    final gen = _generation;
    final face = _face, phone = _phone;
    final toFace = face != null && !_faceBusy;
    final toPhone = phone != null && !_phoneBusy;
    if (!toFace) _dropped++;
    if (!toFace && !toPhone) return; // both busy: drop this frame

    // Time of the frame = when it arrived (the rules measure from here).
    final t = now / 1000.0;
    try {
      // One copy per worker: a WorkerFrame's planes can be opened only once.
      if (toPhone) {
        _phoneBusy = true;
        phone.process(_copy(image, runPhone: true)).then((r) {
          if (gen != _generation) return;
          _phoneBusy = false;
          if (r.error != null) {
            error.value = r.error;
            return;
          }
          final raw = r.phoneScore ?? 0.0;
          final now = _clock.elapsedMilliseconds;
          _byView[r.phoneView ?? PhoneView.stretch] = (now, raw, r.phoneBox);
          var best = (raw, r.phoneBox);
          for (final (at, s, b) in _byView.values) {
            if (now - at <= phoneViewMaxAgeMs && s > best.$1) best = (s, b);
          }
          _phoneAnswer = (score: best.$1, box: best.$2, view: r.phoneView, raw: raw);
          _lastPhoneMs = r.phoneMs;
          final done = _clock.elapsedMilliseconds;
          _phoneAt.add(done);
          _trim(_phoneAt, done);
        }, onError: (Object _) {
          _phoneBusy = false;
        });
      }
      if (toFace) {
        _faceBusy = true;
        face.process(_copy(image, runPhone: false)).then((r) {
          if (gen != _generation) return;
          _faceBusy = false;
          _onFace(r, t);
        }, onError: (Object _) {
          _faceBusy = false;
        });
      }
    } catch (e) {
      _faceBusy = _phoneBusy = false;
      error.value = '$e';
    }
  }

  WorkerFrame _copy(CameraImage image, {required bool runPhone}) =>
      WorkerFrame.fromCameraImage(image, rotation: rotation, mirror: mirror, runPhone: runPhone);

  void _onFace(WorkerResult r, double t) {
    if (r.error != null) {
      error.value = r.error;
      return;
    }
    _processed++;
    final done = _clock.elapsedMilliseconds;
    _processedAt.add(done);
    _trim(_processedAt, done);
    final phone = _phoneAnswer;
    _phoneAnswer = null;
    if (!_frames.isClosed) {
      _frames.add(FrameResult(
        t: t,
        width: r.width,
        height: r.height,
        landmarks: r.points,
        phoneScore: phone?.score,
        phoneBox: phone?.box,
      ));
    }
    stats.value = FrameStats(
      fps: _processedAt.length,
      phoneFps: _phoneAt.length,
      cameraFps: _arrivedAt.length,
      processed: _processed,
      dropped: _dropped,
      last: r,
      lastPhoneMs: _lastPhoneMs,
      lastPhoneView: phone?.view,
      lastPhoneRaw: phone?.raw,
      rotation: rotation,
      mirror: mirror,
      runner: runner,
    );
  }

  static void _trim(List<int> times, int now) {
    while (times.isNotEmpty && times.first < now - 1000) {
      times.removeAt(0);
    }
  }

  void _closeWorkers() {
    _face?.close();
    _phone?.close();
    _face = _phone = null;
    _faceBusy = _phoneBusy = false;
  }

  @override
  Future<void> stop() async {
    _generation++;
    final c = _controller;
    _controller = null;
    _closeWorkers();
    _clock.stop();
    if (c != null) {
      try {
        if (c.value.isStreamingImages) await c.stopImageStream();
      } catch (_) {}
      await c.dispose();
    }
  }

  /// stop() + closes the frames stream for good.
  Future<void> dispose() async {
    await stop();
    await _frames.close();
  }
}
