// All the numbers of the rules, in SECONDS and degrees.
//
// Same names as the settings at the top of step6_full_drowsiness.py and
// step7_drive_guard.py, in camelCase. The defaults are the Python values, so
// the golden test (test/golden_test.dart) can compare Dart with Python.
//
// When a number is changed after tuning on the phone (ON_DEVICE_ENGINE.md
// part 10), write the reason next to it.
import 'package:flutter/foundation.dart';

@immutable
class GuardConfig {
  const GuardConfig({
    // ---- Calibration position guide ----
    this.guideCenterX = 0.5,
    this.guideCenterY = 0.45,
    this.guideCenterTol = 0.10,
    this.faceMinWidth = 0.25,
    this.faceMaxWidth = 0.50,
    this.targetPitch = 0.0,
    this.pitchTol = 10.0,
    this.rollTol = 8.0,
    this.yawTol = 12.0,
    // ---- Calibration ----
    this.calibrationSec = 5.0,
    this.calibrationMaxFrameGap = 0.2,
    this.earRatio = 0.75,
    this.defaultEarThreshold = 0.21,
    this.minEarThreshold = 0.12,
    this.maxEarThreshold = 0.30,
    this.minCalibrationSamples = 30,
    // ---- Eyes ----
    this.eyeWarningSec = 1.0,
    this.eyeClosedSec = 2.0,
    this.eyeCriticalSec = 3.5,
    this.blinkGapSec = 0.3,
    // ---- PERCLOS ----
    this.perclosWindowSec = 60.0,
    this.perclosWarning = 0.15,
    this.perclosDrowsy = 0.30,
    this.perclosDrowsyOff = 0.25,
    this.perclosMinFill = 0.5,
    // ---- Mouth / yawn ----
    this.marThreshold = 0.5,
    this.yawnMinSec = 1.0,
    this.yawnShowSec = 3.0,
    this.mouthGapSec = 0.3,
    this.yawnWindowSec = 300.0,
    this.yawnsForWarning = 3,
    // ---- Head ----
    this.pitchThreshold = 20.0,
    this.headBackThreshold = 20.0,
    this.rollThreshold = 25.0,
    this.headWarningSec = 1.5,
    this.headDrowsySec = 2.5,
    this.headCriticalSec = 4.0,
    this.headGapSec = 0.3,
    this.headDownSign = 1,
    this.tripHeadBaselineSec = 0.0,
    this.tripHeadMaxShift = 25.0,
    this.headYawGate = 0.0,
    this.headPoseWindowSec = 0.0,
    this.headPoseUpdateSec = 5.0,
    this.beepCooldownSec = 1.5,
    // ---- Face lost ----
    this.faceLostGraceSec = 0.5,
    this.faceLostWarningSec = 2.0,
    this.faceLostDrowsySec = 5.0,
    // ---- Phone (Step 7) ----
    this.phoneThreshold = 0.30,
    this.phoneSmoothSec = 0.5,
    this.phoneWarningSec = 1.0,
    this.phoneSec = 3.0,
    this.phoneGapSec = 0.5,
    this.phoneStayThreshold,
    this.phoneOverridesHead = false,
  });

  /// The settings for the real camera (CameraFrameSource). Only the phone
  /// rule differs from Python; FakeFrameSource and the Python comparison
  /// tests keep the defaults.
  ///
  /// Measured on a realme RMX3741: the phone score in hand swings around
  /// 0.30 (0.15 .. 0.55), so with Python's rule (one threshold, 0.5 s gap)
  /// the count kept starting and restarting: a silent WARNING for a second,
  /// then SAFE again with the phone still in hand, and the ear and the chest
  /// rarely reached 3 s. Starting at 0.30 but staying while above 0.15, with
  /// a 1 s average and a 2 s gap: the phone was in the PHONE state 82% of
  /// the time at the face (was 53%), 61% at the ear (20%), 48% at the chest
  /// (12%), and still never with no phone or an empty hand. The alarm stays
  /// up to 2 s after the phone is put down.
  ///
  /// [phoneOverridesHead]: a driver looking at the phone in his hand also
  /// lowers or turns his head, and on the phone the head alarm (DROWSY /
  /// CRITICAL "head down") came before the phone alarm.
  ///
  /// [tripHeadBaselineSec]: the driver's normal head pose is taken again from
  /// the first 15 s of the trip. On the phone (on a stand), sitting normally
  /// read 11..20 deg "down" from the calibration's pose (calibration looks at
  /// the screen, the trip looks ahead), so a short glance down already
  /// passed the 20 deg head-down rule; a real head drop read 42..54 deg.
  ///
  /// [headYawGate]: with the normal pose right, a look to the right (mirror)
  /// read 25..39 deg "head back" and gave the head-back alarm. Measured from
  /// the trip's yaw: right mirror -70..-84, left mirror +22..+32 (the pitch
  /// stayed right there), a head drop forward up to +18, so 30.
  /// Until the trip's yaw is known (first 15 s) the gate is off.
  ///
  /// [headPoseWindowSec]: the first 15 s are often spent looking at the
  /// phone (starting the trip): on the phone that pose read 20 deg of yaw off
  /// the driving one, so the pose is kept up to date from the last minute.
  static const camera = GuardConfig(
    phoneStayThreshold: 0.15,
    phoneSmoothSec: 1.0,
    phoneGapSec: 2.0,
    phoneOverridesHead: true,
    tripHeadBaselineSec: 15.0,
    headYawGate: 30.0,
    headPoseWindowSec: 60.0,
  );

  // ---- Calibration position guide ----
  // The driver must sit inside this frame, at this angle. Calibration only
  // counts the seconds where he is in position.

  /// Where the face center should be (fraction of frame width / height).
  final double guideCenterX, guideCenterY;

  /// Allowed distance from that point (fraction of the frame).
  final double guideCenterTol;

  /// Face width / frame width. Smaller = too far, bigger = too close.
  final double faceMinWidth, faceMaxWidth;

  /// Degrees. 0 = looking straight at the camera.
  final double targetPitch;
  final double pitchTol, rollTol, yawTol;

  // ---- Calibration ----
  /// Seconds IN POSITION, eyes open, looking ahead.
  final double calibrationSec;

  /// A time jump bigger than this (lag) counts as this much only.
  final double calibrationMaxFrameGap;

  /// Eye "closed" = EAR below this share of the driver's normal EAR.
  final double earRatio;

  /// Used if calibration fails (not enough face samples).
  final double defaultEarThreshold;

  /// Safety limits for the calibrated threshold.
  final double minEarThreshold, maxEarThreshold;
  final int minCalibrationSamples;

  // ---- Eyes ----
  /// Eyes closed this long -> WARNING (no sound).
  final double eyeWarningSec;

  /// Eyes closed this long -> DROWSY + beep. company_settings.eye_closed_sec.
  final double eyeClosedSec;

  /// Eyes closed this long -> CRITICAL.
  final double eyeCriticalSec;

  /// Eyes must stay OPEN this long before the closure timer resets.
  final double blinkGapSec;

  // ---- PERCLOS ----
  final double perclosWindowSec;
  final double perclosWarning;
  final double perclosDrowsy;

  /// Stays DROWSY until PERCLOS drops below this (no repeated alarms at 30%).
  final double perclosDrowsyOff;

  /// Share of the window that must be filled before PERCLOS is trusted.
  final double perclosMinFill;

  // ---- Mouth / yawn ----
  final double marThreshold;
  final double yawnMinSec;
  final double yawnShowSec;
  final double mouthGapSec;
  final double yawnWindowSec;
  final int yawnsForWarning;

  // ---- Head (compared with the driver's calibrated normal pose) ----
  /// Degrees DOWN (nodding forward).
  final double pitchThreshold;

  /// Degrees UP (head falling back on the seat).
  final double headBackThreshold;

  /// Degrees to either SIDE (head falling on the shoulder).
  final double rollThreshold;
  final double headWarningSec, headDrowsySec, headCriticalSec, headGapSec;

  /// +1 means "bigger pitch = head lower". Check once on the phone: look
  /// down, the pitch should go UP.
  final int headDownSign;

  /// The first this-many seconds after calibration (or after loading the
  /// saved profile) give the head's normal pitch / roll for this trip, in
  /// place of the calibration's: the median of the frames with the eyes
  /// open. Until then the head rules are off (the eyes, the phone and the
  /// rest still count). 0 = off (Python).
  final double tripHeadBaselineSec;

  /// The trip's pose is ignored (calibration's kept) if it is further than
  /// this many degrees from the calibration's.
  final double tripHeadMaxShift;

  /// Head turned left / right more than this many degrees from the trip's
  /// normal yaw ([DrowsinessDetector.tripYaw]): the pitch is not trusted, so
  /// no "head down" / "head back" (the side rule still counts). Needs
  /// [tripHeadBaselineSec]. 0 = off (Python).
  final double headYawGate;

  /// After the first [tripHeadBaselineSec], the trip's normal pose is the
  /// median of the last this-many seconds (frames with the eyes open and
  /// the head not tilted), every [headPoseUpdateSec]. A head drop or a look
  /// to the side (a few seconds) barely moves a one-minute median, and its
  /// tilted frames are left out. 0 = measured once only.
  final double headPoseWindowSec;
  final double headPoseUpdateSec;

  /// The alarm sound repeats this often while the alarm is on.
  final double beepCooldownSec;

  // ---- Face lost ----
  /// The face model missing a few frames does NOT reset the timers.
  final double faceLostGraceSec;

  /// No face this long while driving normally -> WARNING.
  final double faceLostWarningSec;

  /// No face this long -> DROWSY + beep.
  final double faceLostDrowsySec;

  // ---- Phone (Step 7) ----
  /// Smoothed phone score at or above this = phone in hand.
  /// 0.30 = Step 7's DETECTOR_THRESHOLD for efficientdet_lite0 (the default
  /// model). For phone_model.tflite use model_config.json's threshold.
  final double phoneThreshold;

  /// Average the model output over the last this-many seconds.
  final double phoneSmoothSec;
  final double phoneWarningSec;

  /// Phone this long -> PHONE alarm + beep. company_settings.phone_sec.
  final double phoneSec;

  /// Phone must be gone this long before the timer resets.
  final double phoneGapSec;

  /// Once the phone timer runs, it keeps running while the smoothed score
  /// is at or above this (lower) value. null = [phoneThreshold] (Python).
  final double? phoneStayThreshold;

  /// While the phone timer runs (phone in hand), a head down / to the side
  /// is taken as looking at the phone: no head alarm, the PHONE screen
  /// instead, and no HEAD_NOD event for that time (one PHONE_USE event).
  /// Eyes closed and the other reasons still win. false = Python.
  final bool phoneOverridesHead;

  /// The two numbers the company can change (company_settings).
  GuardConfig withCompanySettings({double? eyeClosedSec, double? phoneSec}) =>
      GuardConfig(
        guideCenterX: guideCenterX,
        guideCenterY: guideCenterY,
        guideCenterTol: guideCenterTol,
        faceMinWidth: faceMinWidth,
        faceMaxWidth: faceMaxWidth,
        targetPitch: targetPitch,
        pitchTol: pitchTol,
        rollTol: rollTol,
        yawTol: yawTol,
        calibrationSec: calibrationSec,
        calibrationMaxFrameGap: calibrationMaxFrameGap,
        earRatio: earRatio,
        defaultEarThreshold: defaultEarThreshold,
        minEarThreshold: minEarThreshold,
        maxEarThreshold: maxEarThreshold,
        minCalibrationSamples: minCalibrationSamples,
        eyeWarningSec: eyeWarningSec,
        eyeClosedSec: eyeClosedSec ?? this.eyeClosedSec,
        eyeCriticalSec: eyeCriticalSec,
        blinkGapSec: blinkGapSec,
        perclosWindowSec: perclosWindowSec,
        perclosWarning: perclosWarning,
        perclosDrowsy: perclosDrowsy,
        perclosDrowsyOff: perclosDrowsyOff,
        perclosMinFill: perclosMinFill,
        marThreshold: marThreshold,
        yawnMinSec: yawnMinSec,
        yawnShowSec: yawnShowSec,
        mouthGapSec: mouthGapSec,
        yawnWindowSec: yawnWindowSec,
        yawnsForWarning: yawnsForWarning,
        pitchThreshold: pitchThreshold,
        headBackThreshold: headBackThreshold,
        rollThreshold: rollThreshold,
        headWarningSec: headWarningSec,
        headDrowsySec: headDrowsySec,
        headCriticalSec: headCriticalSec,
        headGapSec: headGapSec,
        headDownSign: headDownSign,
        tripHeadBaselineSec: tripHeadBaselineSec,
        tripHeadMaxShift: tripHeadMaxShift,
        headYawGate: headYawGate,
        headPoseWindowSec: headPoseWindowSec,
        headPoseUpdateSec: headPoseUpdateSec,
        beepCooldownSec: beepCooldownSec,
        faceLostGraceSec: faceLostGraceSec,
        faceLostWarningSec: faceLostWarningSec,
        faceLostDrowsySec: faceLostDrowsySec,
        phoneThreshold: phoneThreshold,
        phoneSmoothSec: phoneSmoothSec,
        phoneWarningSec: phoneWarningSec,
        phoneSec: phoneSec ?? this.phoneSec,
        phoneGapSec: phoneGapSec,
        phoneStayThreshold: phoneStayThreshold,
        phoneOverridesHead: phoneOverridesHead,
      );
}
