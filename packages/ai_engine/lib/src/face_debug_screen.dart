// Debug screen (person 1): front camera + the 468 face points + the phone
// box + FPS + how long each model takes. Everything on it comes from
// CameraFrameSource itself: the points and the phone from
// CameraFrameSource.frames (the same FrameResults GuardBrain gets), the
// timings from CameraFrameSource.stats. The models run in the worker isolate.
//
// Run on a phone (from the app folder):
//   flutter run -t packages/ai_engine/tool/face_debug_main.dart
import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

import 'camera_frame_source.dart';
import 'face_landmarker.dart' show ModelRunner;
import 'frame_result.dart';
import 'guard_brain.dart';
import 'guard_config.dart';
import 'guard_state.dart';
import 'phone_detector.dart' show PhoneView;

class FaceDebugScreen extends StatefulWidget {
  const FaceDebugScreen({super.key});

  @override
  State<FaceDebugScreen> createState() => _FaceDebugScreenState();
}

/// Average of the last 30 values.
class _Avg {
  static const n = 30;
  final ListQueue<double> _v = ListQueue();
  void add(double x) {
    _v.add(x);
    if (_v.length > n) _v.removeFirst();
  }

  void clear() => _v.clear();
  double get value => _v.isEmpty ? 0 : _v.reduce((a, b) => a + b) / _v.length;
  String get ms => value.toStringAsFixed(1);
}

// To try other thread counts: --dart-define=FACE_THREADS=2 --dart-define=PHONE_THREADS=1
const int _faceThreads = int.fromEnvironment('FACE_THREADS', defaultValue: 2);
const int _phoneThreads = int.fromEnvironment('PHONE_THREADS', defaultValue: 1);
// --dart-define=AI_RES=medium (480x720), --dart-define=SHARP_EYES=false
const String _res = String.fromEnvironment('AI_RES', defaultValue: 'high');
const bool _sharpEyes = bool.fromEnvironment('SHARP_EYES', defaultValue: true);
// How the frame goes into the phone model: the app's default (letterbox +
// square), one of stretch / letterbox / square, or cycle (all three in turn,
// to compare them).
const String _phoneViewName = String.fromEnvironment('PHONE_VIEW');
final List<PhoneView> _phoneViews = switch (_phoneViewName) {
  'cycle' => PhoneView.values,
  'stretch' => const [PhoneView.stretch],
  'letterbox' => const [PhoneView.letterbox],
  'square' => const [PhoneView.square],
  _ => CameraFrameSource.defaultPhoneViews,
};

class _FaceDebugScreenState extends State<FaceDebugScreen> {
  CameraFrameSource? _source;
  StreamSubscription<FrameResult>? _sub;

  /// The real engine on the same frames (same config and saved profile as
  /// the app with the real camera): the EAR, the state and the alarm
  /// latency come from here.
  GuardBrain? _brain;
  StreamSubscription<GuardState>? _stateSub;
  GuardState? _state;
  ModelRunner _runner = ModelRunner.cpu;
  bool _phoneOn = true;
  bool _flipOverlay = false;
  bool _loading = true;
  String? _error;

  FrameResult? _last;
  // The phone model runs every 2nd frame: keep its last answer in between.
  double? _lastPhoneScore;
  Rect? _lastPhoneBox;
  double _maxPhone = 0;

  /// Phone scores of the last 10 s, per view (to compare them).
  final Map<PhoneView, List<(double, double)>> _byView = {};
  final _prepare = _Avg(), _detector = _Avg(), _landmark = _Avg(), _eyes = _Avg(), _phoneMs = _Avg(), _total = _Avg();
  int _detectorRuns = 0;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    for (final a in [_prepare, _detector, _landmark, _eyes, _phoneMs, _total]) {
      a.clear();
    }
    final s = CameraFrameSource(
        runner: _runner,
        withPhone: _phoneOn,
        faceThreads: _faceThreads,
        phoneThreads: _phoneThreads,
        resolution: _res == 'high' ? ResolutionPreset.high : ResolutionPreset.medium,
        sharpEyes: _sharpEyes,
        phoneViews: _phoneViews);
    _source = s;
    s.stats.addListener(_onStats);
    _sub = s.frames.listen((f) {
      _last = f;
      if (f.phoneScore != null) {
        _lastPhoneScore = f.phoneScore;
        _lastPhoneBox = f.phoneBox;
        if (f.phoneScore! > _maxPhone) _maxPhone = f.phoneScore!;
        final st = s.stats.value;
        final view = st?.lastPhoneView ?? PhoneView.stretch;
        final raw = st?.lastPhoneRaw ?? f.phoneScore!;
        final list = _byView.putIfAbsent(view, () => []);
        list.add((f.t, raw));
        list.removeWhere((e) => f.t - e.$1 > 10);
        // In `adb logcat` too, to read every score after the test.
        debugPrint('PHONE t=${f.t.toStringAsFixed(2)} view=${view.name} '
            'score=${raw.toStringAsFixed(3)} best=${f.phoneScore!.toStringAsFixed(3)} '
            'box=${f.phoneBox?.toString() ?? '-'}');
      }
    });
    final brain = GuardBrain(s, config: GuardConfig.camera, driverId: 'guest');
    _brain = brain;
    _stateSub = brain.states.listen((st) => _state = st);
    try {
      await brain.start(); // loads the saved profile (else calibrates), starts s
    } catch (e) {
      if (_runner == ModelRunner.gpu) {
        // GPU delegate not available on this phone: back to CPU.
        await _close();
        _runner = ModelRunner.cpu;
        _error = 'GPU failed, using CPU: $e';
        return _open();
      }
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _close() async {
    final s = _source;
    _source = null;
    await _sub?.cancel();
    _sub = null;
    await _stateSub?.cancel();
    _stateSub = null;
    final brain = _brain;
    _brain = null;
    await brain?.dispose();
    if (s != null) {
      s.stats.removeListener(_onStats);
      await s.dispose();
    }
  }

  void _onStats() {
    final st = _source?.stats.value;
    if (st == null || !mounted) return;
    final r = st.last;
    _prepare.add(r.prepareMs);
    _landmark.add(r.landmarkMs);
    _eyes.add(r.eyesMs);
    if (r.ranDetector) {
      _detector.add(r.detectorMs);
      _detectorRuns++;
    }
    if (st.lastPhoneMs > 0) _phoneMs.add(st.lastPhoneMs);
    _total.add(r.totalMs);
    setState(() {});
  }

  Future<void> _restart({ModelRunner? runner, bool? phone}) async {
    await _close();
    _runner = runner ?? _runner;
    _phoneOn = phone ?? _phoneOn;
    _last = null;
    _state = null;
    _lastPhoneScore = null;
    _lastPhoneBox = null;
    await _open();
  }

  @override
  void dispose() {
    _close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _source;
    final c = s?.controller;
    final st = s?.stats.value;
    final f = _last;
    final pts = f?.landmarks;
    final err = _error ?? s?.error.value;
    final lines = <String>[
      if (err != null) 'ERROR: $err',
      if (st != null)
        'FPS ${st.fps} (camera ${st.cameraFps}, phone ${st.phoneFps}/s)   ${_runner.name.toUpperCase()}   '
            '${f?.width}x${f?.height}  rot ${st.rotation}${st.mirror ? ' mirror' : ''}  '
            'threads $_faceThreads+$_phoneThreads $_res${_sharpEyes ? ' eyes' : ''}',
      'face ${pts == null ? 'NOT found' : 'found'}   '
          'EAR ${_state?.ear?.toStringAsFixed(3) ?? '-'} '
          '(closed below ${_brain?.profile?.earThreshold.toStringAsFixed(3) ?? '-'})',
      if (_state != null)
        '${_state!.level.name}/${_state!.reason.name}'
            '${_state!.calibrationStatus == CalibrationStatus.inProgress ? '  calibrating ${(_state!.calibrationProgress * 100).round()}%' : ''}'
            '   alarm latency ${_state!.lastAlarmLatencyMs?.toStringAsFixed(0) ?? '-'} ms',
      'phone ${_phoneOn ? (_lastPhoneScore?.toStringAsFixed(2) ?? '-') : 'off'}'
          '${_lastPhoneBox != null ? '  (box)' : ''}   max ${_maxPhone.toStringAsFixed(2)}',
      for (final e in _byView.entries)
        if (e.value.isNotEmpty)
          '  ${e.key.name}: 10 s avg ${(e.value.map((x) => x.$2).reduce((a, b) => a + b) / e.value.length).toStringAsFixed(2)}'
              '  max ${e.value.map((x) => x.$2).reduce((a, b) => a > b ? a : b).toStringAsFixed(2)}'
              '  (${e.value.length})',
      'ms: total ${_total.ms} | prepare ${_prepare.ms} | landmark ${_landmark.ms} | eyes ${_eyes.ms} | '
          'detector ${_detector.ms} (${_detectorRuns}x) | phone ${_phoneOn ? _phoneMs.ms : 'off'}',
      if (st != null) 'face frames ${st.processed}, skipped ${st.dropped} (face worker busy)',
    ];

    return ColoredBox(
      color: const Color(0xFF000000),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: c == null || !c.value.isInitialized
                    ? Text(err ?? (_loading ? 'Starting camera...' : 'No camera'), style: _style)
                    : AspectRatio(
                        aspectRatio: f != null && f.width > 0 ? f.width / f.height : 1 / c.value.aspectRatio,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CameraPreview(c),
                            CustomPaint(painter: _Painter(f, _lastPhoneBox, _lastPhoneScore, _flipOverlay)),
                          ],
                        ),
                      ),
              ),
            ),
            Container(
              width: double.infinity,
              color: const Color(0xCC000000),
              padding: const EdgeInsetsDirectional.all(8),
              child: Text(lines.join('\n'), style: _style),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.all(6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  _button('Phone model ${_phoneOn ? 'ON' : 'OFF'}',
                      _loading ? null : () => _restart(phone: !_phoneOn)),
                  _button('Rotate +90', s == null ? null : () => setState(() => s.rotation = (s.rotation + 90) % 360)),
                  _button('Mirror', s == null ? null : () => setState(() => s.mirror = !s.mirror)),
                  _button('Flip dots', () => setState(() => _flipOverlay = !_flipOverlay)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _style = TextStyle(color: Color(0xFFFFFFFF), fontSize: 13, height: 1.3);

  Widget _button(String text, VoidCallback? onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: onTap == null ? const Color(0xFF444444) : const Color(0xFF1E6FD9),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(text, style: _style),
        ),
      );
}

class _Painter extends CustomPainter {
  _Painter(this.frame, this.phoneBox, this.phoneScore, this.flip);
  final FrameResult? frame;
  final Rect? phoneBox;
  final double? phoneScore;
  final bool flip;

  static const _eyes = {362, 385, 387, 263, 373, 380, 33, 160, 158, 133, 153, 144};

  @override
  void paint(Canvas canvas, Size size) {
    final f = frame;
    if (f == null || f.width == 0) return;
    final sx = size.width / f.width, sy = size.height / f.height;
    double x(double v) => flip ? size.width - v * sx : v * sx;

    final p = f.landmarks;
    if (p != null) {
      final dot = Paint()..color = const Color(0xFF00E676);
      final eye = Paint()..color = const Color(0xFFFF1744);
      final r = math.max(1.2, size.width / 300);
      for (var i = 0; i < p.length; i++) {
        final isEye = _eyes.contains(i);
        canvas.drawCircle(Offset(x(p[i].dx), p[i].dy * sy), isEye ? r * 1.8 : r, isEye ? eye : dot);
      }
    }

    final b = phoneBox;
    if (b != null) {
      final rect = Rect.fromLTRB(x(b.left), b.top * sy, x(b.right), b.bottom * sy);
      canvas.drawRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = const Color(0xFFFFC400));
      final tp = TextPainter(
        text: TextSpan(
            text: 'phone ${phoneScore?.toStringAsFixed(2) ?? ''}',
            style: const TextStyle(color: Color(0xFFFFC400), fontSize: 14)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(math.min(rect.left, rect.right), math.min(rect.top, rect.bottom) - 18));
    }
  }

  @override
  bool shouldRepaint(_Painter old) => true;
}
