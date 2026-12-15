// Checks the Dart phone-model decoding (phone_detector.dart) on a real photo
// against MediaPipe's ObjectDetector (what Python's Step 7 uses), without a
// phone. Python only runs model.invoke(); the tensor filling, the anchors and
// the box decoding are the real Dart code.
//
// The photo has no phone in it, so this checks the "person" class: the
// decoding is the same for every class, only the label number changes.
//
// Run:  cd packages/ai_engine && flutter test tool/phone_check_test.dart
// Needs the same Python packages as tool/face_check_test.dart.
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:ai_engine/src/camera_frames.dart';
import 'package:ai_engine/src/phone_detector.dart';
import 'package:flutter_test/flutter_test.dart';

final _dir = Directory.systemTemp.createTempSync('phone_check').path;
const _py = 'python';

/// Runs efficientdet_lite0 in Python: (scores 19206x90, boxes 19206x4).
(Float32List, Float32List) _runModel(Float32List input) {
  final inPath = '$_dir/in.f32';
  File(inPath).writeAsBytesSync(input.buffer.asUint8List());
  final r = Process.runSync(
      _py, ['tool/face_check.py', 'run', 'assets/models/efficientdet_lite0.tflite', inPath, '$_dir/out']);
  if (r.exitCode != 0) throw Exception(r.stderr);
  Float32List read(int i) => File('$_dir/out$i.f32').readAsBytesSync().buffer.asFloat32List();
  final a = read(0), b = read(1);
  return a.length == phoneAnchorCount * phoneClasses ? (a, b) : (b, a);
}

PhoneDetection? pipeline(CameraFrame frame, int label) {
  final input = Float32List(phoneInputSize * phoneInputSize * 3);
  final toFrame = Affine.stretch(frame.width, frame.height, phoneInputSize);
  frame.fillTensor(input, phoneInputSize, toFrame, lo: -1, hi: 1);
  final (scores, boxes) = _runModel(input);
  return decodeBest(scores, boxes, ssdAnchors(), label: label)?.mapped(toFrame);
}

void main() {
  late Map<String, dynamic> expected;

  setUpAll(() {
    final r = Process.runSync(_py, ['tool/face_check.py', 'prepare', _dir]);
    if (r.exitCode != 0) throw Exception(r.stderr);
    expected = jsonDecode(File('$_dir/expected.json').readAsStringSync());
  });

  void compare(String name, PhoneDetection? got) {
    final want = expected['person'] as Map<String, dynamic>;
    final b = [for (final v in want['box'] as List) (v as num).toDouble()];
    final wantBox = Rect.fromLTRB(b[0], b[1], b[2], b[3]);
    expect(got, isNotNull);
    final g = got!.box;
    final worst = [
      (g.left - wantBox.left).abs(),
      (g.top - wantBox.top).abs(),
      (g.right - wantBox.right).abs(),
      (g.bottom - wantBox.bottom).abs(),
    ].reduce((x, y) => x > y ? x : y);
    print('$name: score Dart ${got.score.toStringAsFixed(4)} vs MediaPipe '
        '${(want['score'] as num).toStringAsFixed(4)} | box Dart $g vs MediaPipe $wantBox '
        '| worst edge ${worst.toStringAsFixed(1)} px');
    expect(got.score, closeTo((want['score'] as num).toDouble(), 0.03));
    expect(worst, lessThan(8.0));
  }

  test('upright BGRA frame: "person" box and score like MediaPipe', () {
    final w = expected['width'] as int, h = expected['height'] as int;
    final frame = CameraFrame.bgra(
        rawWidth: w, rawHeight: h, bytes: File('$_dir/frame.bgra').readAsBytesSync(), rowStride: w * 4);
    compare('BGRA', pipeline(frame, 0));
  });

  test('front camera YUV420 (270 deg + mirror): same result', () {
    final rw = expected['raw_width'] as int, rh = expected['raw_height'] as int;
    final yuv = File('$_dir/frame.i420').readAsBytesSync();
    final ySize = rw * rh, cSize = (rw ~/ 2) * (rh ~/ 2);
    final frame = CameraFrame.yuv420(
      rawWidth: rw,
      rawHeight: rh,
      y: Uint8List.sublistView(yuv, 0, ySize),
      u: Uint8List.sublistView(yuv, ySize, ySize + cSize),
      v: Uint8List.sublistView(yuv, ySize + cSize, ySize + 2 * cSize),
      yRowStride: rw,
      uvRowStride: rw ~/ 2,
      uvPixelStride: 1,
      rotation: 270,
      mirror: true,
    );
    compare('YUV 270 + mirror', pipeline(frame, 0));
  });

  test('no phone in the photo: "cell phone" score is below 0.1 (score 0)', () {
    final w = expected['width'] as int, h = expected['height'] as int;
    final frame = CameraFrame.bgra(
        rawWidth: w, rawHeight: h, bytes: File('$_dir/frame.bgra').readAsBytesSync(), rowStride: w * 4);
    expect(pipeline(frame, cellPhoneLabel), isNull);
  });
}
