// phone_detector.dart without the model: the anchors and the box decoding.
// (The check on a real photo against MediaPipe is tool/phone_check_test.dart.)
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Rect;

import 'package:ai_engine/src/camera_frames.dart';
import 'package:ai_engine/src/phone_detector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final anchors = ssdAnchors();

  test('19206 anchors, the same as the model metadata', () {
    expect(anchors.length, phoneAnchorCount);
    // Values read from the model's DETECTOR_METADATA.
    void same(int i, List<double> want) {
      final a = anchors[i];
      expect([a.x, a.y, a.w, a.h], [for (final v in want) closeTo(v, 1e-5)], reason: 'anchor $i');
    }

    same(0, [0.0125, 0.0125, 0.075, 0.075]);
    same(1, [0.0125, 0.0125, 0.10606602, 0.05303301]);
    same(2, [0.0125, 0.0125, 0.05303301, 0.10606602]);
    same(3, [0.0125, 0.0125, 0.09449408, 0.09449408]);
    same(9, [0.0375, 0.0125, 0.075, 0.075]); // next cell: x moves first
    same(1600 * 9, [0.025, 0.025, 0.15, 0.15]); // first anchor of level 4
    same(phoneAnchorCount - 1, [0.8333333, 0.8333333, 1.122462, 2.244924]);
  });

  test('decoding: best "cell phone" anchor, box from (y, x, h, w)', () {
    final scores = Float32List(phoneAnchorCount * phoneClasses);
    final boxes = Float32List(phoneAnchorCount * 4);
    // A cat everywhere, a weak phone at anchor 5, a strong one at 1234.
    for (var i = 0; i < phoneAnchorCount; i++) {
      scores[i * phoneClasses + 16] = 0.9;
    }
    scores[5 * phoneClasses + cellPhoneLabel] = 0.2;
    scores[1234 * phoneClasses + cellPhoneLabel] = 0.8;
    boxes.setAll(1234 * 4, [0.5, -0.25, math.log(2), 0]); // y, x, h, w

    final d = decodeBest(scores, boxes, anchors)!;
    expect(d.score, closeTo(0.8, 1e-6));
    final a = anchors[1234];
    final cx = a.x - 0.25 * a.w, cy = a.y + 0.5 * a.h;
    expect(d.box.center.dx, closeTo(cx, 1e-6));
    expect(d.box.center.dy, closeTo(cy, 1e-6));
    expect(d.box.width, closeTo(a.w, 1e-6));
    expect(d.box.height, closeTo(2 * a.h, 1e-6));
  });

  test('nothing above 0.1 -> null (Python: phone score 0)', () {
    final scores = Float32List(phoneAnchorCount * phoneClasses);
    scores[7 * phoneClasses + cellPhoneLabel] = 0.09;
    expect(decodeBest(scores, Float32List(phoneAnchorCount * 4), anchors), isNull);
  });

  test('box -> frame pixels with the stretch map (no letterbox)', () {
    const d = PhoneDetection(0.7, Rect.fromLTRB(0.25, 0.5, 0.75, 1.0));
    final m = d.mapped(Affine.stretch(480, 640, phoneInputSize));
    expect(m.box.left, closeTo(120, 1e-6));
    expect(m.box.top, closeTo(320, 1e-6));
    expect(m.box.right, closeTo(360, 1e-6));
    expect(m.box.bottom, closeTo(640, 1e-6));
    expect(m.score, 0.7);
  });

  test('phone views: what part of a 720 x 1280 frame each one feeds the model', () {
    Offset at(PhoneView v, double x, double y) => v.affine(720, 1280, 320).apply(x, y);
    // stretch: the whole frame, corners to corners.
    expect(at(PhoneView.stretch, 320, 320).dx, closeTo(720, 1e-9));
    expect(at(PhoneView.stretch, 320, 320).dy, closeTo(1280, 1e-9));
    // letterbox: the whole frame, same scale both ways (4x), bars left/right.
    expect(at(PhoneView.letterbox, 0, 0).dy, closeTo(0, 1e-9));
    expect(at(PhoneView.letterbox, 0, 320).dy, closeTo(1280, 1e-9));
    expect(at(PhoneView.letterbox, 160, 160).dx, closeTo(360, 1e-9));
    // square: 720 x 720 from the middle (y 280..1000), 2.25x both ways.
    expect(at(PhoneView.square, 0, 0).dx, closeTo(0, 1e-9));
    expect(at(PhoneView.square, 0, 0).dy, closeTo(280, 1e-9));
    expect(at(PhoneView.square, 320, 320).dx, closeTo(720, 1e-9));
    expect(at(PhoneView.square, 320, 320).dy, closeTo(1000, 1e-9));
  });
}
