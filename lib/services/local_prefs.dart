import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

/// Small things the app keeps on the phone.
class LocalPrefs {
  static const _calibratedKey = 'face_calibrated';

  /// Set when the driver finishes Calibration on this phone.
  /// Used until the backend has `PUT /me/face-profile`.
  static Future<bool> isCalibrated() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_calibratedKey) ?? false;
  }

  static Future<void> setCalibrated(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_calibratedKey, value);
  }
}

/// Local storage for completed/recorded trips and their alert events.
class LocalTripStore {
  static const _tripsKey = 'local_trips_v1';
  static const _eventsPrefix = 'local_trip_events_v1_';

  static String _eventsKey(String tripId) => '$_eventsPrefix$tripId';

  static String _riskLevelToString(RiskLevel? level) {
    switch (level) {
      case RiskLevel.low:
        return 'LOW';
      case RiskLevel.medium:
        return 'MEDIUM';
      case RiskLevel.high:
        return 'HIGH';
      case null:
        return 'LOW';
    }
  }

  static Map<String, dynamic> _tripToJson(Trip trip) => {
        'id': trip.id,
        'status': trip.status,
        'startTime': trip.startTime?.toIso8601String(),
        'endTime': trip.endTime?.toIso8601String(),
        'distanceKm': trip.distanceKm,
        'riskValue': trip.riskValue,
        'riskLevel':
            trip.riskLevel == null ? null : _riskLevelToString(trip.riskLevel),
        'drowsyCount': trip.drowsyCount,
        'phoneCount': trip.phoneCount,
      };

  static Map<String, dynamic> _eventToJson(TripEvent event) => {
        'type': event.type,
        'time': event.time?.toIso8601String(),
        'durationSec': event.durationSec,
        'severity':
            event.severity == null ? null : _riskLevelToString(event.severity),
      };

  static Future<List<Trip>> getTrips() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_tripsKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      final trips = decoded
          .whereType()
          .map((item) => Trip.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      final epoch = DateTime.fromMillisecondsSinceEpoch(0);
      trips.sort(
          (a, b) => (b.startTime ?? epoch).compareTo(a.startTime ?? epoch));
      return trips;
    } catch (_) {
      return [];
    }
  }

  static Future<List<TripEvent>> getTripEvents(String tripId) async {
    if (tripId.isEmpty) return [];
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_eventsKey(tripId));
    if (raw == null || raw.isEmpty) return [];

    try {
      final decoded = jsonDecode(raw);
      return TripEvent.listFrom(decoded);
    } catch (_) {
      return [];
    }
  }

  /// Saves or updates a trip locally and stores its alert events.
  /// Returns the saved [Trip] (with a generated local id if empty).
  static Future<Trip> saveTrip(
    Trip trip, {
    List<TripEvent> events = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final id = trip.id.trim().isNotEmpty
        ? trip.id.trim()
        : 'local_${DateTime.now().millisecondsSinceEpoch}';

    final drowsyFromEvents = events.where((e) => !e.isPhone).length;
    final phoneFromEvents = events.where((e) => e.isPhone).length;

    final savedTrip = Trip(
      id: id,
      status: trip.status.isEmpty ? 'ENDED' : trip.status,
      startTime: trip.startTime,
      endTime: trip.endTime,
      distanceKm: trip.distanceKm,
      riskValue: trip.riskValue,
      riskLevel: trip.riskLevel,
      drowsyCount: trip.drowsyCount > 0 ? trip.drowsyCount : drowsyFromEvents,
      phoneCount: trip.phoneCount > 0 ? trip.phoneCount : phoneFromEvents,
    );

    final existing = await getTrips();
    final updated = <Trip>[
      savedTrip,
      ...existing.where((t) => t.id != id),
    ];

    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    updated.sort(
        (a, b) => (b.startTime ?? epoch).compareTo(a.startTime ?? epoch));

    await prefs.setString(
      _tripsKey,
      jsonEncode(updated.map(_tripToJson).toList()),
    );

    final sortedEvents = [...events];
    sortedEvents.sort(
      (a, b) => (a.time ?? epoch).compareTo(b.time ?? epoch),
    );
    await prefs.setString(
      _eventsKey(id),
      jsonEncode(sortedEvents.map(_eventToJson).toList()),
    );

    return savedTrip;
  }

  static Future<void> clearTrips() async {
    final prefs = await SharedPreferences.getInstance();
    final trips = await getTrips();
    for (final t in trips) {
      if (t.id.isNotEmpty) {
        await prefs.remove(_eventsKey(t.id));
      }
    }
    await prefs.remove(_tripsKey);
  }
}