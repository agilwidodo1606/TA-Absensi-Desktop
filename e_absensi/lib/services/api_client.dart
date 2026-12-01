import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'auth_service.dart';

/// Response envelope standar sesuai kontrak backend E-Absensi (utils.APIResponse)
class ApiResponse<T> {
  final bool success;
  final String code;
  final String message;
  final T? data;
  final List<dynamic>? errors;
  final int statusCode;

  const ApiResponse({
    required this.success,
    required this.code,
    required this.message,
    this.data,
    this.errors,
    required this.statusCode,
  });

  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    int statusCode, {
    T Function(dynamic data)? parser,
  }) {
    return ApiResponse<T>(
      success: json['success'] == true,
      code: json['code']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      data: parser != null && json['data'] != null
          ? parser(json['data'])
          : (json['data'] as T?),
      errors: json['errors'] is List ? (json['errors'] as List) : null,
      statusCode: statusCode,
    );
  }

  factory ApiResponse.error({
    required String message,
    String code = 'NETWORK_ERROR',
    int statusCode = 500,
  }) {
    return ApiResponse<T>(
      success: false,
      code: code,
      message: message,
      statusCode: statusCode,
    );
  }
}

/// Klien HTTP terpusat untuk komunikasi dengan E-Absensi Backend (Go + Gin)
class ApiClient {
  static String get baseUrl => AuthService.baseUrl;

  /// Header otentikasi Bearer JWT
  static Map<String, String> get authHeaders {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = AuthService.accessToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// Cek konektivitas server backend (/api/status)
  static Future<bool> isBackendAvailable() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/status'))
          .timeout(const Duration(seconds: 3));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        return body is Map && body['success'] == true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// GET Request
  static Future<ApiResponse<T>> get<T>(
    String path, {
    Map<String, String>? queryParams,
    T Function(dynamic data)? parser,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(queryParameters: queryParams);
      }

      final response =
          await http.get(uri, headers: authHeaders).timeout(timeout);

      final Map<String, dynamic> json = jsonDecode(response.body);
      return ApiResponse.fromJson(json, response.statusCode, parser: parser);
    } catch (e) {
      debugPrint('[ApiClient GET Error] $path: $e');
      return ApiResponse.error(
        message: 'Gagal terhubung ke backend ($e)',
      );
    }
  }

  /// POST Request
  static Future<ApiResponse<T>> post<T>(
    String path, {
    dynamic body,
    T Function(dynamic data)? parser,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      final response = await http
          .post(
            uri,
            headers: authHeaders,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(timeout);

      final Map<String, dynamic> json = jsonDecode(response.body);
      return ApiResponse.fromJson(json, response.statusCode, parser: parser);
    } catch (e) {
      debugPrint('[ApiClient POST Error] $path: $e');
      return ApiResponse.error(
        message: 'Gagal terhubung ke backend ($e)',
      );
    }
  }

  /// PATCH Request
  static Future<ApiResponse<T>> patch<T>(
    String path, {
    dynamic body,
    T Function(dynamic data)? parser,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      final response = await http
          .patch(
            uri,
            headers: authHeaders,
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(timeout);

      final Map<String, dynamic> json = jsonDecode(response.body);
      return ApiResponse.fromJson(json, response.statusCode, parser: parser);
    } catch (e) {
      debugPrint('[ApiClient PATCH Error] $path: $e');
      return ApiResponse.error(
        message: 'Gagal terhubung ke backend ($e)',
      );
    }
  }

  /// DELETE Request
  static Future<ApiResponse<T>> delete<T>(
    String path, {
    T Function(dynamic data)? parser,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      final response =
          await http.delete(uri, headers: authHeaders).timeout(timeout);

      final Map<String, dynamic> json = jsonDecode(response.body);
      return ApiResponse.fromJson(json, response.statusCode, parser: parser);
    } catch (e) {
      debugPrint('[ApiClient DELETE Error] $path: $e');
      return ApiResponse.error(
        message: 'Gagal terhubung ke backend ($e)',
      );
    }
  }

  /// Upload File Multipart (POST /schedules/import/preview, dll)
  static Future<ApiResponse<T>> uploadFile<T>(
    String path, {
    required String fieldName,
    required List<int> fileBytes,
    required String filename,
    Map<String, String>? extraFields,
    T Function(dynamic data)? parser,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      final request = http.MultipartRequest('POST', uri);

      // Auth token
      final token = AuthService.accessToken;
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.headers['Accept'] = 'application/json';

      // Extra text fields
      if (extraFields != null) {
        request.fields.addAll(extraFields);
      }

      // File multipart
      request.files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          fileBytes,
          filename: filename,
        ),
      );

      final streamedResponse = await request.send().timeout(timeout);
      final response = await http.Response.fromStream(streamedResponse);

      final Map<String, dynamic> json = jsonDecode(response.body);
      return ApiResponse.fromJson(json, response.statusCode, parser: parser);
    } catch (e) {
      debugPrint('[ApiClient Upload Error] $path: $e');
      return ApiResponse.error(
        message: 'Gagal mengunggah file ke backend ($e)',
      );
    }
  }

  /// Download File Binary (GET /schedules/template, export, dll)
  static Future<List<int>?> downloadBytes(
    String path, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      final response =
          await http.get(uri, headers: authHeaders).timeout(timeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      }
      return null;
    } catch (e) {
      debugPrint('[ApiClient Download Error] $path: $e');
      return null;
    }
  }
}
