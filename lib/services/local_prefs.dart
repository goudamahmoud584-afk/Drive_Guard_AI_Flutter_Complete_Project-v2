import 'package:shared_preferences/shared_preferences.dart';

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
