import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String baseUrl =
      'https://driveguard-backend-production-0faaafc1.up.railway.app';

  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('$baseUrl/auth/login');

    try {
      final response = await http
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'x-client': 'mobile',
            },
            body: jsonEncode({
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 30));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final token = data['token'];

        if (token == null) {
          throw Exception('Server did not return a login token.');
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', token.toString());

        return Map<String, dynamic>.from(data);
      }

      if (response.statusCode == 401) {
        throw Exception('Email or password is incorrect.');
      }

      if (response.statusCode == 403) {
        throw Exception('Account disabled or wrong account type.');
      }

      throw Exception(
        data is Map
            ? data['detail']?.toString() ?? 'Login failed.'
            : 'Login failed.',
      );
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Could not connect to the server.');
    }
  }
}