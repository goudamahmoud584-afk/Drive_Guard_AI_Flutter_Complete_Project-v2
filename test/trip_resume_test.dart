// A trip cut off in the middle (app killed, phone off): it was saved as a
// draft (ACTIVE, endTime = last save). On the next app start the driver can
// continue it within 10 min; older ones are ended on their own.
import 'package:drive_guard_ai/screens/trip_and_monitoring_flow.dart';
import 'package:drive_guard_ai/services/api_service.dart';
import 'package:drive_guard_ai/services/local_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 12, 15, 22, 0);

Future<void> _draft(String id, {required DateTime start, DateTime? lastSave}) =>
    LocalTripStore.saveTrip(
      Trip(id: id, status: 'ACTIVE', startTime: start, endTime: lastSave, distanceKm: 4.2),
      events: [
        TripEvent(type: 'EYE_CLOSURE', time: start.add(const Duration(minutes: 1))),
        TripEvent(type: 'PHONE_USE', time: start.add(const Duration(minutes: 2))),
      ],
    );

Future<Trip> _trip(String id) async =>
    (await LocalTripStore.getTrips()).singleWhere((t) => t.id == id);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a trip cut off 3 min ago can be continued', () async {
    await _draft('local_a',
        start: _now.subtract(const Duration(minutes: 20)),
        lastSave: _now.subtract(const Duration(minutes: 3)));
    final t = await TripTimerController.unfinishedTrip(now: _now);
    expect(t?.id, 'local_a');
    expect((await _trip('local_a')).status, 'ACTIVE'); // untouched until chosen
  });

  test('older than 10 min, or never saved with a time: ended on its own', () async {
    await _draft('local_old',
        start: _now.subtract(const Duration(hours: 2)),
        lastSave: _now.subtract(const Duration(minutes: 50)));
    await _draft('local_no_time', start: _now.subtract(const Duration(hours: 3)));
    expect(await TripTimerController.unfinishedTrip(now: _now), isNull);

    final old = await _trip('local_old');
    expect(old.status, 'ENDED');
    expect(old.endTime, _now.subtract(const Duration(minutes: 50)));
    expect(old.duration, const Duration(minutes: 70));
    expect(old.distanceKm, 4.2);
    expect((await LocalTripStore.getTripEvents('local_old')).length, 2);

    final noTime = await _trip('local_no_time');
    expect(noTime.status, 'ENDED');
    expect(noTime.endTime, noTime.startTime);
  });

  test('two cut-off trips: the newest is offered, the other is ended', () async {
    await _draft('local_1',
        start: _now.subtract(const Duration(minutes: 40)),
        lastSave: _now.subtract(const Duration(minutes: 8)));
    await _draft('local_2',
        start: _now.subtract(const Duration(minutes: 7)),
        lastSave: _now.subtract(const Duration(minutes: 1)));
    final t = await TripTimerController.unfinishedTrip(now: _now);
    expect(t?.id, 'local_2');
    expect((await _trip('local_1')).status, 'ENDED');
  });

  test('ending it keeps the events and the alert counts', () async {
    await _draft('local_b',
        start: _now.subtract(const Duration(minutes: 20)),
        lastSave: _now.subtract(const Duration(minutes: 2)));
    final t = (await TripTimerController.unfinishedTrip(now: _now))!;
    final ended = await TripTimerController.closeUnfinished(t);
    expect(ended.status, 'ENDED');
    expect(ended.drowsyCount, 1);
    expect(ended.phoneCount, 1);
    expect((await LocalTripStore.getTripEvents('local_b')).length, 2);
    expect(await TripTimerController.unfinishedTrip(now: _now), isNull);
  });

  test('the draft save of a running trip has its last-save time', () async {
    TripTimerController.tripId = 'local_run';
    TripTimerController.startedAt = DateTime.now().subtract(const Duration(minutes: 5));
    TripTimerController.endedAt = null;
    await TripTimerController.saveDraft();
    final d = await _trip('local_run');
    expect(d.status, 'ACTIVE');
    expect(DateTime.now().difference(d.endTime!).inSeconds, lessThan(5));

    // Once the trip ended, a late draft does nothing.
    TripTimerController.endedAt = DateTime.now();
    await LocalTripStore.saveTrip(
        Trip(id: 'local_run', status: 'ENDED', startTime: d.startTime, endTime: d.endTime));
    await TripTimerController.saveDraft();
    expect((await _trip('local_run')).status, 'ENDED');
  });
}
