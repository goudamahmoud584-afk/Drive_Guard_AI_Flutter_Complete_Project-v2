// GuardConfig.camera's phone rule: start at 0.30, stay while above 0.15,
// 1 s average, 2 s gap. The default (Python) rule is in the golden tests.
import 'package:ai_engine/ai_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// Feeds [score] 4 times a second from [from] to [to] (seconds).
  void feed(PhoneLogic p, double from, double to, double Function(double t) score) {
    for (var t = from; t < to - 1e-9; t += 0.25) {
      p.update(score(t), t);
    }
  }

  // A phone in hand whose score swings around 0.30, like on the phone:
  // 1 s at 0.40, then 0.75 s at 0.18, again and again.
  double swinging(double t) => (t % 1.75) < 1.0 ? 0.40 : 0.18;

  test('Python rule: a score swinging around 0.30 never reaches the alarm', () {
    final p = PhoneLogic();
    feed(p, 0, 8, swinging);
    expect(p.state, isNot(PhoneState.alarm));
    expect(p.events, isEmpty);
  });

  test('camera rule: the same score keeps the timer going -> alarm, one event', () {
    final p = PhoneLogic(config: GuardConfig.camera);
    var alarmAt = -1.0;
    for (var t = 0.0; t < 8; t += 0.25) {
      p.update(swinging(t), t);
      if (alarmAt < 0 && p.state == PhoneState.alarm) alarmAt = t;
    }
    expect(alarmAt, inInclusiveRange(3.0, 4.0));
    // Phone put down: the alarm stays up to the 2 s gap, then one event.
    feed(p, 8, 11, (_) => 0.0);
    expect(p.state, PhoneState.ok);
    expect(p.events, hasLength(1));
    expect(p.events.single.type, GuardEventType.phoneUse);
  });

  test('camera rule: below 0.30 the timer does not start (no phone)', () {
    final p = PhoneLogic(config: GuardConfig.camera);
    feed(p, 0, 10, (_) => 0.25);
    expect(p.state, PhoneState.ok);
    expect(p.seconds(10), 0);
  });
}
