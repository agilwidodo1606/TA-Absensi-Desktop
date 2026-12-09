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

  /// Mengambil nama field pertama dari daftar `errors` backend (422).
  String? get firstErrorField {
    final list = errors;
    if (list == null || list.isEmpty) return null;
    final first = list.first;
    if (first is Map) {
      final field = first['field']?.toString();
      if (field != null && field.isNotEmpty) return field;
    }
    return null;
  }

  /// Mengambil pesan error terbaik untuk ditampilkan ke pengguna.
  String get bestErrorMessage {
    final list = errors;
    if (list != null && list.isNotEmpty) {
      final first = list.first;
      if (first is Map && first['message'] != null) {
        final msg = first['message'].toString().trim();
        if (msg.isNotEmpty) return msg;
      } else if (first != null && first.toString().trim().isNotEmpty) {
        return first.toString().trim();
      }
    }
    if (message.trim().isNotEmpty) return message.trim();
    return 'Terjadi kesalahan pada server (HTTP $statusCode).';
  }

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

  factory ApiResponse.fromHttpResponse(
    http.Response response, {
    T Function(dynamic data)? parser,
  }) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        return ApiResponse.fromJson(
          decoded,
          response.statusCode,
          parser: parser,
        );
      }
    } catch (_) {}
    return ApiResponse.error(
      message: response.body.isNotEmpty
          ? 'Respons server tidak valid (HTTP ${response.statusCode}).'
          : 'Server mengembalikan respons kosong (HTTP ${response.statusCode}).',
      code: 'INVALID_RESPONSE',
      statusCode: response.statusCode,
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

/// Response unduhan file biner dari backend beserta detail error JSON bila gagal.
class ApiBinaryResponse {
  final int statusCode;
  final List<int>? bytes;
  final String? filename;
  final ApiResponse<dynamic>? error;

  const ApiBinaryResponse({
    required this.statusCode,
    this.bytes,
    this.filename,
    this.error,
  });

  bool get isSuccess => statusCode >= 200 && statusCode < 300 && bytes != null;
}

/// Klien HTTP terpusat untuk komunikasi dengan E-Absensi Backend (Go + Gin)
class ApiClient {
  static String get baseUrl => AuthService.baseUrl;

  /// Hook opsional khusus pengujian agar unit test dapat menyuntikkan MockClient.
  @visibleForTesting
  static http.Client? testClient;

  static Future<http.Response> _sendGet(Uri uri, Map<String, String> headers) {
    final client = testClient;
    if (client != null) {
      return client.get(uri, headers: headers);
    }
    return http.get(uri, headers: headers);
  }

  static Future<http.Response> _sendPost(
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) {
    final client = testClient;
    if (client != null) {
      return client.post(uri, headers: headers, body: body);
    }
    return http.post(uri, headers: headers, body: body);
  }

  static Future<http.Response> _sendPut(
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) {
    final client = testClient;
    if (client != null) {
      return client.put(uri, headers: headers, body: body);
    }
    return http.put(uri, headers: headers, body: body);
  }

  static Future<http.Response> _sendPatch(
    Uri uri,
    Map<String, String> headers,
    String? body,
  ) {
    final client = testClient;
    if (client != null) {
      return client.patch(uri, headers: headers, body: body);
    }
    return http.patch(uri, headers: headers, body: body);
  }

  static Future<http.Response> _sendDelete(
    Uri uri,
    Map<String, String> headers,
  ) {
    final client = testClient;
    if (client != null) {
      return client.delete(uri, headers: headers);
    }
    return http.delete(uri, headers: headers);
  }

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
      final res = await _sendGet(
        Uri.parse('$baseUrl/api/status'),
        const {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 3));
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
    Map<String, dynamic>? queryParams,
    T Function(dynamic data)? parser,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(
          queryParameters: queryParams.map(
            (key, value) => MapEntry(key, value.toString()),
          ),
        );
      }

      final response =
          await _sendGet(uri, authHeaders).timeout(timeout);

      return ApiResponse.fromHttpResponse(response, parser: parser);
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
      final response = await _sendPost(
        uri,
        authHeaders,
        body != null ? jsonEncode(body) : null,
      ).timeout(timeout);

      return ApiResponse.fromHttpResponse(response, parser: parser);
    } catch (e) {
      debugPrint('[ApiClient POST Error] $path: $e');
      return ApiResponse.error(
        message: 'Gagal terhubung ke backend ($e)',
      );
    }
  }

  /// PUT Request
  static Future<ApiResponse<T>> put<T>(
    String path, {
    dynamic body,
    T Function(dynamic data)? parser,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      final response = await _sendPut(
        uri,
        authHeaders,
        body != null ? jsonEncode(body) : null,
      ).timeout(timeout);

      return ApiResponse.fromHttpResponse(response, parser: parser);
    } catch (e) {
      debugPrint('[ApiClient PUT Error] $path: $e');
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
      final response = await _sendPatch(
        uri,
        authHeaders,
        body != null ? jsonEncode(body) : null,
      ).timeout(timeout);

      return ApiResponse.fromHttpResponse(response, parser: parser);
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
      final response = await _sendDelete(uri, authHeaders).timeout(timeout);

      return ApiResponse.fromHttpResponse(response, parser: parser);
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

  /// Download File Binary dengan status & error JSON terstruktur (export Excel/PDF/lampiran).
  static Future<ApiBinaryResponse> download(
    String path, {
    Map<String, dynamic>? queryParams,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(
          queryParameters: queryParams.map(
            (key, value) => MapEntry(key, value.toString()),
          ),
        );
      }

      final headers = <String, String>{'Accept': '*/*'};
      final token = AuthService.accessToken;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await _sendGet(uri, headers).timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final disposition = response.headers['content-disposition'] ?? '';
        String? filename;
        final match = RegExp(
          r'filename[^;=\n]*=((["\x27]).*?\2|[^;\n]*)',
          caseSensitive: false,
        ).firstMatch(disposition);
        if (match != null) {
          filename = match.group(1)?.replaceAll('"', '').replaceAll("'", '').trim();
        }
        return ApiBinaryResponse(
          statusCode: response.statusCode,
          bytes: response.bodyBytes,
          filename: filename,
        );
      }

      return ApiBinaryResponse(
        statusCode: response.statusCode,
        error: ApiResponse.fromHttpResponse(response),
      );
    } catch (e) {
      debugPrint('[ApiClient Download Error] $path: $e');
      return ApiBinaryResponse(
        statusCode: 500,
        error: ApiResponse.error(
          message: 'Gagal terhubung ke backend ($e)',
        ),
      );
    }
  }

  /// Download File Binary (GET /schedules/template, export, dll)
  static Future<List<int>?> downloadBytes(
    String path, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final res = await download(path, timeout: timeout);
    return res.isSuccess ? res.bytes : null;
  }
}
