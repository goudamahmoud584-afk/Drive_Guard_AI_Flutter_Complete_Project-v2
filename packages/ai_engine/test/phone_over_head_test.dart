// GuardConfig.camera's phoneOverridesHead: a driver looking down at the
// phone in his hand gets the PHONE alarm and one PHONE_USE event, not a
// head-down alarm and a HEAD_NOD event. The default (Python) is unchanged.
import 'package:ai_engine/ai_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const profile = DriverProfile(
    earThreshold: 0.225, baselineEar: 0.30, baselinePitch: 0.0, baselineRoll: 0.0);

// 16 s normal (GuardConfig.camera measures the trip's head pose in the
// first 15 s, with no head rule), 8 s phone in hand with the head down
// (pitch 30), 4 s normal.
const lookingAtPhone = FakeScenario('looking at the phone', [
  FakeSegment.normal(16),
  FakeSegment(8, pitch: 30, phone: 0.9),
  FakeSegment.normal(4),
]);

Future<(List<GuardState>, List<GuardEvent>)> play(FakeScenario s, GuardConfig config) async {
  final brain = GuardBrain(FakeFrameSource(s, realtime: false), config: config);
  brain.detector.loadProfile(profile);
  final events = <GuardEvent>[];
  final sub = brain.events.listen(events.add);
  final states = [for (final f in s.frames()) brain.handleFrame(f)];
  await pumpEventQueue();
  await sub.cancel();
  return (states, events);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('camera: phone in hand + head down -> PHONE alarm, phone sound, one PHONE_USE', () async {
    final (states, events) = await play(lookingAtPhone, GuardConfig.camera);
    final during = states.where((s) => s.t >= 16 && s.t < 24).toList();
    // Never the head alarm while the phone is in hand.
    expect(during.where((s) => s.reason == GuardReason.headDown && s.level != GuardLevel.warning),
        isEmpty);
    expect(during.any((s) => s.level == GuardLevel.phone && s.shouldBeep), isTrue);
    expect(events.map((e) => e.type), [GuardEventType.phoneUse]);
  });

  test('Python default: the same frames give the head alarm and a HEAD_NOD too', () async {
    final (states, events) = await play(lookingAtPhone, const GuardConfig());
    expect(states.any((s) => s.reason == GuardReason.headDown && s.level == GuardLevel.critical),
        isTrue);
    expect(events.map((e) => e.type), containsAll([GuardEventType.headNod, GuardEventType.phoneUse]));
  });

  test('camera: head down with no phone is still the head alarm', () async {
    final (states, events) = await play(
        const FakeScenario('head down', [FakeSegment.normal(16), FakeSegment.headDown(6)]),
        GuardConfig.camera);
    expect(states.any((s) => s.reason == GuardReason.headDown && s.level == GuardLevel.critical),
        isTrue);
  });
}
