// GuardConfig.camera: the head's normal pose is measured again in the first
// 15 s of the trip (tripHeadBaselineSec), as on the phone: sitting normally
// read ~15 deg "down" from the calibration's pose, a real head drop ~45.
import 'package:ai_engine/ai_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const _profile = DriverProfile(
    earThreshold: 0.26, baselineEar: 0.35, baselinePitch: -6.0, baselineRoll: 2.0);

DrowsinessDetector _detector(GuardConfig config) =>
    DrowsinessDetector(config: config)..loadProfile(_profile);

/// Feeds 20 fps frames from [from] to [to] s; returns the worst state seen.
DrowsinessState _run(DrowsinessDetector d, double from, double to,
    {required double pitch, double roll = 2.0, double ear = 0.35, double yaw = 3.0}) {
  var worst = DrowsinessState.alert;
  for (var t = from; t < to; t += 0.05) {
    final s = d.update(ear, 0.05, pitch, t, roll: roll, yaw: yaw);
    if (s.index > worst.index) worst = s;
  }
  return worst;
}

void main() {
  test('the trip pose replaces the calibration pose for the head rules', () {
    final d = _detector(GuardConfig.camera);
    // Sitting normally reads 15 deg down from the calibration (-6 + 15).
    expect(_run(d, 0, 16, pitch: 9.0), DrowsinessState.alert);
    expect(d.tripPitch, closeTo(9.0, 1e-9));
    expect(d.headPitch0, closeTo(9.0, 1e-9));
    // A 3 s glance 10 deg further down: 25 deg from the calibration (would
    // be DROWSY "head down"), 10 deg from the trip pose: nothing.
    expect(_run(d, 16, 19, pitch: 19.0), DrowsinessState.alert);
    // A real head drop (+45 from the calibration) still alarms.
    expect(_run(d, 19, 24, pitch: 39.0), DrowsinessState.critical);
    expect(d.reasonCode, GuardReason.headDown);
    // The saved profile keeps the calibration's pose.
    expect(d.profile()!.baselinePitch, -6.0);
  });

  test('without it (Python defaults) the same glance alarms', () {
    final d = _detector(const GuardConfig());
    _run(d, 0, 16, pitch: 9.0);
    expect(d.tripPitch, isNull);
    expect(_run(d, 16, 19, pitch: 19.0), DrowsinessState.drowsy);
  });

  test('a trip pose too far from the calibration is ignored', () {
    final d = _detector(GuardConfig.camera);
    _run(d, 0, 16, pitch: 30.0); // 36 deg from the calibration
    expect(d.tripPitch, isNull);
    expect(d.headPitch0, -6.0);
  });

  test('closed-eye frames are left out, and a new profile starts over', () {
    final d = _detector(GuardConfig.camera);
    _run(d, 0, 8, pitch: 9.0);
    _run(d, 8, 16, pitch: 25.0, ear: 0.10); // eyes closed: not counted
    expect(d.tripPitch, closeTo(9.0, 1e-9));
    d.loadProfile(_profile);
    expect(d.tripPitch, isNull);
    expect(d.headPitch0, -6.0);
  });

  test('head turned to the side: no head back / down, the side rule stays', () {
    final d = _detector(GuardConfig.camera);
    _run(d, 0, 16, pitch: 9.0);
    expect(d.tripYaw, closeTo(3.0, 1e-9));
    // Looking right at the mirror for 5 s: the pitch reads 30 deg "back".
    expect(_run(d, 16, 21, pitch: -21.0, yaw: 40.0), DrowsinessState.alert);
    // Same pitch, facing ahead: a real head back.
    expect(_run(d, 21, 26, pitch: -21.0), DrowsinessState.critical);
    expect(d.reasonCode, GuardReason.headBack);
    _run(d, 26, 30, pitch: 9.0);
    // Turned and the head on the shoulder: still alarms.
    expect(_run(d, 30, 35, pitch: -21.0, yaw: 40.0, roll: 40.0), DrowsinessState.critical);
    expect(d.reasonCode, GuardReason.headSide);
  });

  test('the yaw gate is off with the Python defaults', () {
    final d = _detector(const GuardConfig());
    expect(_run(d, 0, 5, pitch: -30.0, yaw: 40.0), DrowsinessState.critical);
  });

  test('a stand off to the side: facing ahead reads ~44 deg yaw', () {
    // Measured on the phone: ahead 44, right mirror -30, a head drop 60.
    final d = _detector(GuardConfig.camera);
    _run(d, 0, 16, pitch: 9.0, yaw: 44.0);
    expect(d.tripYaw, closeTo(44.0, 1e-9));
    expect(_run(d, 16, 21, pitch: -21.0, yaw: -30.0), DrowsinessState.alert);
    expect(_run(d, 21, 26, pitch: 9.0, yaw: 44.0), DrowsinessState.alert);
    expect(_run(d, 26, 31, pitch: 55.0, yaw: 60.0), DrowsinessState.critical);
    expect(d.reasonCode, GuardReason.headDown);
  });

  test('no head rule while the trip pose is measured; the eyes still count', () {
    final d = _detector(GuardConfig.camera);
    // On the phone: 23 deg "down" from the calibration, sitting normally.
    expect(_run(d, 0, 6, pitch: 17.0, yaw: 44.0), DrowsinessState.alert);
    expect(_run(d, 6, 10, pitch: 17.0, yaw: 44.0, ear: 0.10), DrowsinessState.critical);
    expect(d.reasonCode, GuardReason.eyesClosed);
    _run(d, 10, 16, pitch: 17.0, yaw: 44.0);
    expect(d.tripPitch, closeTo(17.0, 1e-9));
    expect(_run(d, 16, 21, pitch: 57.0, yaw: 50.0), DrowsinessState.critical);
    expect(d.reasonCode, GuardReason.headDown);
  });

  test('the pose follows the last minute: the first 15 s looked at the screen', () {
    // On the phone: starting the trip (looking at the screen) read yaw ~22,
    // driving ~43. Fixed after 15 s, sitting normally read 20 deg "turned".
    final d = _detector(GuardConfig.camera);
    _run(d, 0, 16, pitch: 9.0, yaw: 22.0);
    expect(d.tripYaw, closeTo(22.0, 1e-9));
    _run(d, 16, 80, pitch: 12.0, yaw: 43.0);
    expect(d.tripYaw, closeTo(43.0, 1e-9));
    expect(d.tripPitch, closeTo(12.0, 1e-9));
    // A head drop (eyes open) alarms and does not move the pose: its frames
    // are left out.
    expect(_run(d, 80, 86, pitch: 52.0, yaw: 50.0), DrowsinessState.critical);
    expect(d.reasonCode, GuardReason.headDown);
    expect(d.tripPitch, closeTo(12.0, 1e-9));
    // A head down that sneaks under the threshold for 10 s barely moves the
    // one-minute median.
    _run(d, 86, 96, pitch: 12.0, yaw: 43.0);
    _run(d, 96, 106, pitch: 28.0, yaw: 43.0);
    expect(d.tripPitch, closeTo(12.0, 1e-9));
  });

  test('without the window the pose is measured once', () {
    final d = _detector(const GuardConfig(tripHeadBaselineSec: 15, headYawGate: 30));
    _run(d, 0, 16, pitch: 9.0, yaw: 22.0);
    _run(d, 16, 80, pitch: 12.0, yaw: 43.0);
    expect(d.tripYaw, closeTo(22.0, 1e-9));
    expect(d.tripPitch, closeTo(9.0, 1e-9));
  });
}
