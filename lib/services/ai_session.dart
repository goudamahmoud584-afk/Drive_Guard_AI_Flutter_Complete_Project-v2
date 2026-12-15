// The one AI engine of the app (GuardBrain + ai_bridge.dart), for the screens.
//
// The engine runs on the real front camera + models (CameraFrameSource).
// Other sources, for trying things out:
//   flutter run --dart-define=AI_SOURCE=fake [--dart-define=AI_SCENARIO="short trip"]
//       scripted scenarios (FakeFrameSource), no camera
//   flutter run --dart-define=AI_SOURCE=off
//       no engine: the screens keep their old demo behavior
// `flutter test` runs with the engine off (no camera there), unless the
// test sets AI_SOURCE. --dart-define=AI_LOG=true prints the `AI t=` line
// every second, for tuning on the phone.
//
// With the camera, this session owns the app's only CameraController
// ([camera]): the calibration and trip screens show it instead of opening
// their own (Android cannot open the camera twice).
import 'dart:async';
import 'dart:io' show Platform;

import 'package:ai_engine/ai_engine.dart';
import 'package:camera/camera.dart' show CameraController, ResolutionPreset;
import 'package:flutter/foundation.dart';

import 'ai_bridge.dart';
import 'api_service.dart';

class AiSession {
  AiSession._();

  static const String _sourceDefine = String.fromEnvironment('AI_SOURCE');
  static final String _sourceName = _sourceDefine.isNotEmpty
      ? _sourceDefine
      : (_inFlutterTest ? 'off' : 'camera');
  static bool get _inFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// The `AI t=` line in `adb logcat` (--dart-define=AI_LOG=true).
  static const bool _logLines = bool.fromEnvironment('AI_LOG');
  static const String _scenarioName =
      String.fromEnvironment('AI_SCENARIO', defaultValue: 'short trip');

  /// The screens follow the engine (else they keep their old demo behavior).
  static bool get enabled => _sourceName == 'fake' || usesCamera;

  /// The real camera (else the scripted scenarios).
  static bool get usesCamera => _sourceName == 'camera';

  /// The engine's camera, for CameraPreview. null when it is not open (or
  /// with the scenarios).
  static final ValueNotifier<CameraController?> camera = ValueNotifier(null);

  /// Why the engine could not start (e.g. no camera permission), else null.
  static final ValueNotifier<String?> error = ValueNotifier(null);

  /// The last state of the engine, null when it is not running.
  static final ValueNotifier<GuardState?> state = ValueNotifier(null);

  static GuardBrain? _brain;
  static AiBridge? _bridge;
  static StreamSubscription<GuardState>? _states;

  static bool get isRunning => _brain != null;

  /// Starts the engine for a trip (alarms + events on) or for calibration
  /// (always calibrates; no alarms). Stops any engine already running.
  static Future<void> start({required bool calibration}) async {
    await stop();
    error.value = null;
    final source = _source(calibration);
    _cam = source is CameraFrameSource ? source : null;
    final brain = GuardBrain(source,
        // Real camera: the phone rule tuned on the phone (GuardConfig.camera).
        config: usesCamera ? GuardConfig.camera : const GuardConfig(),
        driverId: ApiService.currentUser?.id ?? 'guest');
    _brain = brain;
    _states = brain.states.listen((s) {
      state.value = s;
      if (usesCamera && _logLines) _log(s, brain);
    });
    if (!calibration) _bridge = AiBridge(brain)..attach();
    try {
      await brain.start(mode: calibration ? GuardMode.calibration : GuardMode.monitoring);
    } catch (e) {
      debugPrint('AiSession: could not start: $e');
      if (_brain == brain) {
        await stop();
        error.value = '$e';
      }
      return;
    }
    if (_brain == brain) camera.value = source.controller;
  }

  /// Stops the engine and the alarm. The events so far are already in the trip.
  static Future<void> stop() async {
    final brain = _brain, bridge = _bridge, states = _states;
    _brain = null;
    _bridge = null;
    _states = null;
    camera.value = null; // screens stop showing it before it is disposed
    await bridge?.detach();
    await states?.cancel();
    await brain?.dispose();
    state.value = null;
  }

  static double _lastLog = -1;
  static CameraFrameSource? _cam;

  /// Real camera only: one line a second in `adb logcat` (tag flutter), to
  /// see why the engine decided what it did while tuning on the phone.
  static void _log(GuardState s, GuardBrain brain) {
    if (s.t - _lastLog < 1.0 && s.t >= _lastLog) return;
    _lastLog = s.t;
    String f(double? v, [int d = 3]) => v?.toStringAsFixed(d) ?? '-';
    final p = brain.profile;
    final fw = s.faceBox?.width;
    debugPrint('AI t=${f(s.t, 1)} ${s.level.name}/${s.reason.name} face=${s.faceFound} '
        'faceW=${fw == null ? '-' : '${fw.round()}/${s.frameWidth}'} fps=${_cam?.stats.value?.fps ?? '-'} '
        'ear=${f(s.ear)} mar=${f(s.mar)} pitch=${f(s.pitch, 1)} roll=${f(s.roll, 1)} '
        'eyeSec=${f(s.eyeClosedSec, 1)} headSec=${f(s.headTiltSec, 1)} '
        'phone=${f(s.phoneScore, 2)}/${f(s.phoneSec, 1)}s calib=${s.calibrationStatus.name} '
        '${f(s.calibrationProgress, 2)} | profile earThr=${f(p?.earThreshold)} '
        'baseEar=${f(p?.baselineEar)} basePitch=${f(p?.baselinePitch, 1)} baseRoll=${f(p?.baselineRoll, 1)} '
        'head0=${f(brain.detector.headPitch0, 1)}/${f(brain.detector.headRoll0, 1)}'
        '${brain.detector.tripPitch == null ? '' : '(trip)'} '
        'yaw=${f(brain.detector.lastYaw, 1)}/${f(brain.detector.tripYaw, 1)} '
        'latency=${f(s.lastAlarmLatencyMs, 0)}ms'
        '${_speed()}');
  }

  /// Where the time of a face frame goes (worker ms) and how many frames
  /// the camera sent / the face worker had no time for.
  static String _speed() {
    final st = _cam?.stats.value;
    if (st == null) return '';
    final r = st.last;
    String m(double v) => v.toStringAsFixed(0);
    return ' | ms total=${m(r.totalMs)} prep=${m(r.prepareMs)} lm=${m(r.landmarkMs)} '
        'eyes=${m(r.eyesMs)} det=${m(r.detectorMs)} phone=${m(st.lastPhoneMs)} '
        'cam=${st.cameraFps} phoneFps=${st.phoneFps} dropped=${st.dropped}';
  }

  /// Completes when the calibrated profile is saved on the phone.
  static Future<void> get profileSaved => _brain?.profileSaved ?? Future.value();

  // Camera size: high (720x1280) by default; --dart-define=AI_RES=medium for 480x720.
  static ResolutionPreset get _resolution =>
      const String.fromEnvironment('AI_RES') == 'medium' ? ResolutionPreset.medium : ResolutionPreset.high;

  static FrameSource _source(bool calibration) {
    if (usesCamera) return CameraFrameSource(resolution: _resolution);
    if (calibration) return FakeFrameSource(FakeScenario.calibration);
    final scenario = FakeScenario.all.firstWhere((s) => s.name == _scenarioName,
        orElse: () => FakeScenario.shortTrip);
    return FakeFrameSource(scenario, loop: true);
  }
}
