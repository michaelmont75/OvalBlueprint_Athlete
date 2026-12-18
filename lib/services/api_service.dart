import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_service.dart';

class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://ovalblueprint.com/api/v1',
  );
}

class ApiResult<T> {
  final T? data;
  final String? error;
  final int statusCode;

  const ApiResult._(this.data, this.error, this.statusCode);

  factory ApiResult.success(T data, int statusCode) =>
      ApiResult._(data, null, statusCode);

  factory ApiResult.failure(String error, int statusCode) =>
      ApiResult._(null, error, statusCode);

  bool get isSuccess => error == null;
}

class ApiService {
  ApiService({http.Client? client, AuthService? authService})
    : _client = client ?? http.Client(),
      _authService = authService ?? AuthService();

  final http.Client _client;
  final AuthService _authService;

  Future<Map<String, String>> _headers() async {
    final token = await _authService.getToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<ApiResult<Map<String, dynamic>>> login(
    String email,
    String password,
  ) async {
    try {
      final response = await _client.post(
        Uri.parse('${ApiConfig.baseUrl}/athlete/auth/login'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'email': email, 'password': password}),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final token = body['token']?.toString();
        final user = body['user'];
        if (token == null || user is! Map) {
          return ApiResult.failure(
            'Invalid login response',
            response.statusCode,
          );
        }
        await _authService.saveSession(token, {
          ...Map<String, dynamic>.from(user),
          if (body['athlete'] is Map) 'athlete': body['athlete'],
        });
        return ApiResult.success(body, response.statusCode);
      }

      final message = _extractError(response.body) ?? 'Login failed';
      return ApiResult.failure(message, response.statusCode);
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<ApiResult<Map<String, dynamic>>> getDashboard() async {
    return _getJson('/athlete/dashboard', 'Failed to load dashboard');
  }

  Future<ApiResult<Map<String, dynamic>>> getCurrentAthlete() async {
    return _getJson('/athlete/auth/user', 'Failed to validate session');
  }

  Future<ApiResult<Map<String, dynamic>>> getEnergySystems() async {
    try {
      final response = await _client.get(
        Uri.parse('${ApiConfig.baseUrl}/athlete/energy-systems'),
        headers: await _headers(),
      );

      if (response.statusCode != 200) {
        await _handleUnauthorized(response.statusCode);
        return ApiResult.failure(
          _extractError(response.body) ?? 'Failed to load energy systems',
          response.statusCode,
        );
      }

      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic>) {
        return ApiResult.success(body, response.statusCode);
      }
      return ApiResult.failure(
        'Invalid energy systems response',
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<ApiResult<List<Map<String, dynamic>>>> getGoalEvents() async {
    try {
      final response = await _client.get(
        Uri.parse('${ApiConfig.baseUrl}/athlete/goal-events'),
        headers: await _headers(),
      );

      if (response.statusCode != 200) {
        await _handleUnauthorized(response.statusCode);
        return ApiResult.failure(
          _extractError(response.body) ?? 'Failed to load goal events',
          response.statusCode,
        );
      }

      final body = jsonDecode(response.body);
      if (body is Map<String, dynamic>) {
        final raw = body['goalEvents'];
        if (raw is List) {
          return ApiResult.success(
            raw
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList(),
            response.statusCode,
          );
        }
        return ApiResult.failure(
          'Invalid goal events response',
          response.statusCode,
        );
      }
      return ApiResult.failure(
        'Invalid goal events response',
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<ApiResult<Map<String, dynamic>>> calculateTrainingTime({
    required double distance,
    int? energySystemId,
    double? intensityPercent,
    int? eventId,
  }) async {
    try {
      final response = await _client.post(
        Uri.parse('${ApiConfig.baseUrl}/athlete/training-time'),
        headers: await _headers(),
        body: jsonEncode({
          'distance': distance,
          'energySystemId': ?energySystemId,
          'intensityPercent': ?intensityPercent,
          'eventId': ?eventId,
        }),
      );

      final decoded = jsonDecode(response.body);

      if (response.statusCode == 200 && decoded is Map) {
        return ApiResult.success(
          Map<String, dynamic>.from(decoded),
          response.statusCode,
        );
      }

      await _handleUnauthorized(response.statusCode);
      return ApiResult.failure(
        _extractError(response.body) ?? 'Unable to calculate training time',
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<ApiResult<List<Map<String, dynamic>>>> getMeets() async {
    try {
      final response = await _client.get(
        Uri.parse('${ApiConfig.baseUrl}/athlete/meets'),
        headers: await _headers(),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body is List) {
          return ApiResult.success(
            body
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList(),
            response.statusCode,
          );
        }
        return ApiResult.failure('Invalid meets response', response.statusCode);
      }

      await _handleUnauthorized(response.statusCode);
      return ApiResult.failure(
        _extractError(response.body) ?? 'Failed to load meets',
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<ApiResult<Map<String, dynamic>>> updateMeetResults({
    required int meetId,
    required List<Map<String, dynamic>> events,
  }) async {
    try {
      final response = await _client.put(
        Uri.parse('${ApiConfig.baseUrl}/athlete/meets/$meetId'),
        headers: await _headers(),
        body: jsonEncode({'events': events}),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body is Map) {
          return ApiResult.success(
            Map<String, dynamic>.from(body),
            response.statusCode,
          );
        }
        return ApiResult.failure('Invalid meet response', response.statusCode);
      }

      await _handleUnauthorized(response.statusCode);
      return ApiResult.failure(
        _extractError(response.body) ?? 'Failed to update meet results',
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<ApiResult<Map<String, dynamic>>> createMeet({
    required String title,
    required String date,
    String? venue,
    required List<Map<String, dynamic>> events,
  }) async {
    try {
      final response = await _client.post(
        Uri.parse('${ApiConfig.baseUrl}/athlete/meets'),
        headers: await _headers(),
        body: jsonEncode({
          'title': title,
          'date': date,
          if (venue != null && venue.isNotEmpty) 'venue': venue,
          'events': events,
        }),
      );

      if (response.statusCode == 201) {
        final body = jsonDecode(response.body);
        if (body is Map) {
          return ApiResult.success(
            Map<String, dynamic>.from(body),
            response.statusCode,
          );
        }
        return ApiResult.failure('Invalid meet response', response.statusCode);
      }

      await _handleUnauthorized(response.statusCode);
      return ApiResult.failure(
        _extractError(response.body) ?? 'Failed to create meet',
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<ApiResult<void>> registerDevice(String token, String platform) async {
    try {
      final response = await _client.post(
        Uri.parse('${ApiConfig.baseUrl}/athlete/devices'),
        headers: await _headers(),
        body: jsonEncode({'token': token, 'platform': platform}),
      );

      if (response.statusCode == 204) {
        return ApiResult.success(null, response.statusCode);
      }

      await _handleUnauthorized(response.statusCode);
      return ApiResult.failure(
        _extractError(response.body) ?? 'Failed to register device',
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<void> logout() async {
    final headers = await _headers();
    try {
      await _client.post(
        Uri.parse('${ApiConfig.baseUrl}/athlete/auth/logout'),
        headers: headers,
      );
    } catch (_) {
      // Local logout must still succeed when offline.
    }
    await _authService.logout();
  }

  Future<ApiResult<Map<String, dynamic>>> _getJson(
    String path,
    String fallbackError,
  ) async {
    try {
      final response = await _client.get(
        Uri.parse('${ApiConfig.baseUrl}$path'),
        headers: await _headers(),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body is Map<String, dynamic>) {
          return ApiResult.success(body, response.statusCode);
        }
        if (body is Map) {
          return ApiResult.success(
            Map<String, dynamic>.from(body),
            response.statusCode,
          );
        }
        return ApiResult.failure(fallbackError, response.statusCode);
      }

      await _handleUnauthorized(response.statusCode);
      return ApiResult.failure(
        _extractError(response.body) ?? fallbackError,
        response.statusCode,
      );
    } catch (e) {
      return ApiResult.failure(_networkError(e), 0);
    }
  }

  Future<void> _handleUnauthorized(int statusCode) async {
    if (statusCode == 401) {
      await _authService.logout();
      AuthService.sessionExpired.value++;
    }
  }

  String? _extractError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map) {
        final message = decoded['message'] ?? decoded['error'];
        if (message is String && message.isNotEmpty) {
          return message;
        }
        if (decoded['errors'] is Map) {
          final errors = decoded['errors'] as Map;
          for (final value in errors.values) {
            if (value is List && value.isNotEmpty) {
              return value.first.toString();
            }
          }
        }
      }
    } catch (_) {
      // Ignore non-JSON error bodies.
    }
    return null;
  }

  String _networkError(Object error) {
    if (error is http.ClientException) {
      return 'Network error. Check your connection and try again.';
    }
    return 'Unable to reach the server. Check your connection and try again.';
  }
}
