import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';

class AuthService {
  static const _kAccessToken = 'auth_access_token';
  static const _kRefreshToken = 'auth_refresh_token';
  static const _kCurrentUser = 'auth_current_user';

  static String get defaultBaseUrl {
    if (kIsWeb) return 'http://localhost:8080';
    try {
      if (Platform.isAndroid) return 'http://10.0.2.2:8080';
    } catch (_) {}
    return 'http://localhost:8080';
  }

  static String baseUrl = defaultBaseUrl;

  static String? accessToken;
  static String? refreshToken;
  static String? lastError;
  static int? lastStatusCode;

  static bool get isLoggedIn =>
      accessToken != null && accessToken!.trim().isNotEmpty;

  /// Memulihkan sesi login (JWT & profil user) dari SharedPreferences.
  static Future<void> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedAccess = prefs.getString(_kAccessToken);
      final savedRefresh = prefs.getString(_kRefreshToken);
      final savedUser = prefs.getString(_kCurrentUser);

      if (savedAccess != null && savedAccess.isNotEmpty) {
        accessToken = savedAccess;
      }
      if (savedRefresh != null && savedRefresh.isNotEmpty) {
        refreshToken = savedRefresh;
      }
      if (savedUser != null && savedUser.isNotEmpty) {
        final decoded = jsonDecode(savedUser);
        if (decoded is Map<String, dynamic>) {
          Session.currentUser = decoded;
        }
      }
    } catch (_) {}
  }

  /// Menyimpan sesi login ke SharedPreferences agar tetap bertahan saat reload.
  static Future<void> saveSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (accessToken != null && accessToken!.isNotEmpty) {
        await prefs.setString(_kAccessToken, accessToken!);
      }
      if (refreshToken != null && refreshToken!.isNotEmpty) {
        await prefs.setString(_kRefreshToken, refreshToken!);
      }
      if (Session.currentUser != null) {
        await prefs.setString(_kCurrentUser, jsonEncode(Session.currentUser));
      }
    } catch (_) {}
  }

  /// Menghapus sesi login lokal (saat logout / keluar sistem).
  static Future<void> clearSession() async {
    accessToken = null;
    refreshToken = null;
    Session.currentUser = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kAccessToken);
      await prefs.remove(_kRefreshToken);
      await prefs.remove(_kCurrentUser);
    } catch (_) {}
  }

  // =========================================================================
  // LOGIN
  // =========================================================================
  static Future<bool> verifyLogin(String identifier, String pass) async {
    lastError = null;
    lastStatusCode = null;

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/login'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'identifier': identifier,
              'password': pass,
            }),
          )
          .timeout(const Duration(seconds: 15));

      lastStatusCode = response.statusCode;
      final result = jsonDecode(response.body);

      if (result is! Map<String, dynamic>) {
        lastError = 'Format respons server tidak valid.';
        return false;
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          result['success'] == true) {
        final data = result['data'];

        if (data is! Map<String, dynamic>) {
          lastError = 'Data login tidak ditemukan.';
          return false;
        }

        accessToken = data['access_token']?.toString();
        refreshToken = data['refresh_token']?.toString();

        if (data['user'] is Map<String, dynamic>) {
          Session.currentUser = data['user'] as Map<String, dynamic>;
        }

        if (accessToken == null || accessToken!.isEmpty) {
          lastError = 'Access token tidak ditemukan.';
          return false;
        }

        await saveSession();
        return true;
      }

      lastError = _extractMessage(result) ??
          'Login gagal. Periksa email dan kata sandi.';
      return false;
    } catch (e) {
      lastError = 'Tidak dapat menghubungi backend ($baseUrl). Pastikan server berjalan.';
      return false;
    }
  }

  // =========================================================================
  // REGISTER
  // =========================================================================
  static Future<bool> register({
    required String name,
    required String email,
    required String nisn,
    required String password,
    String? username,
  }) async {
    lastError = null;
    lastStatusCode = null;

    try {
      final payload = <String, dynamic>{
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'nisn': nisn.trim(),
        'password': password,
      };
      if (username != null && username.trim().isNotEmpty) {
        payload['username'] = username.trim();
      }

      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/register'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));

      lastStatusCode = response.statusCode;
      final result = jsonDecode(response.body);

      if (result is! Map<String, dynamic>) {
        lastError = 'Format respons server tidak valid.';
        return false;
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          result['success'] == true) {
        return true;
      }

      lastError = _extractMessage(result) ?? 'Registrasi gagal.';
      return false;
    } catch (e) {
      lastError = 'Tidak dapat menghubungi backend ($baseUrl). Pastikan server berjalan.';
      return false;
    }
  }

  // =========================================================================
  // OTP & FORGOT PASSWORD
  // =========================================================================
  static Future<bool> sendOtp(String email) async {
    lastError = null;
    lastStatusCode = null;

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/forgot-password'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': email.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      lastStatusCode = response.statusCode;
      final result = jsonDecode(response.body);

      if (result is! Map<String, dynamic>) {
        lastError = 'Format respons server tidak valid.';
        return false;
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          result['success'] == true) {
        return true;
      }

      lastError = _extractMessage(result) ?? 'Gagal mengirim kode OTP.';
      return false;
    } catch (e) {
      lastError = 'Tidak dapat menghubungi backend ($baseUrl). Pastikan server berjalan.';
      return false;
    }
  }

  static Future<bool> resendOtp(String email) async {
    lastError = null;
    lastStatusCode = null;

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/forgot-password/resend'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': email.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      lastStatusCode = response.statusCode;
      final result = jsonDecode(response.body);

      if (result is! Map<String, dynamic>) {
        lastError = 'Format respons server tidak valid.';
        return false;
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          result['success'] == true) {
        return true;
      }

      lastError = _extractMessage(result) ?? 'Gagal mengirim ulang kode OTP.';
      return false;
    } catch (e) {
      lastError = 'Tidak dapat menghubungi backend ($baseUrl). Pastikan server berjalan.';
      return false;
    }
  }

  static Future<bool> verifyOtp(String code, [String? email]) async {
    lastError = null;
    lastStatusCode = null;
    final targetEmail = email ?? Session.surelPemulihan;

    if (targetEmail == null || targetEmail.isEmpty) {
      lastError = 'Surel pemulihan belum diisi.';
      return false;
    }

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/forgot-password/verify-otp'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': targetEmail.trim(),
              'code': code.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      lastStatusCode = response.statusCode;
      final result = jsonDecode(response.body);

      if (result is! Map<String, dynamic>) {
        lastError = 'Format respons server tidak valid.';
        return false;
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          result['success'] == true) {
        return true;
      }

      lastError = _extractMessage(result) ?? 'Kode OTP tidak valid.';
      return false;
    } catch (e) {
      lastError = 'Tidak dapat menghubungi backend ($baseUrl). Pastikan server berjalan.';
      return false;
    }
  }

  static Future<bool> resetPassword(
    String newPassword, [
    String? email,
    String? code,
  ]) async {
    lastError = null;
    lastStatusCode = null;
    final targetEmail = email ?? Session.surelPemulihan;
    final targetCode = code ?? Session.kodeOtp;

    if (targetEmail == null || targetEmail.isEmpty) {
      lastError = 'Surel pemulihan tidak ditemukan.';
      return false;
    }
    if (targetCode == null || targetCode.isEmpty) {
      lastError = 'Kode OTP tidak ditemukan.';
      return false;
    }

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/forgot-password/verify'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'email': targetEmail.trim(),
              'code': targetCode.trim(),
              'new_password': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 15));

      lastStatusCode = response.statusCode;
      final result = jsonDecode(response.body);

      if (result is! Map<String, dynamic>) {
        lastError = 'Format respons server tidak valid.';
        return false;
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          result['success'] == true) {
        return true;
      }

      lastError = _extractMessage(result) ?? 'Gagal memperbarui kata sandi.';
      return false;
    } catch (e) {
      lastError = 'Tidak dapat menghubungi backend ($baseUrl). Pastikan server berjalan.';
      return false;
    }
  }

  // =========================================================================
  // COMPLETE GOOGLE PROFILE
  // =========================================================================
  static Future<bool> completeGoogleProfile({
    required String name,
    required String email,
    required String nisn,
    String? idToken,
  }) async {
    lastError = null;
    lastStatusCode = null;

    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/google'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'id_token': idToken ?? 'mock_google_id_token',
              'nisn': nisn.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      lastStatusCode = response.statusCode;
      final result = jsonDecode(response.body);

      if (result is! Map<String, dynamic>) {
        lastError = 'Format respons server tidak valid.';
        return false;
      }

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          result['success'] == true) {
        final data = result['data'];
        if (data is Map<String, dynamic>) {
          accessToken = data['access_token']?.toString();
          refreshToken = data['refresh_token']?.toString();
          if (data['user'] is Map<String, dynamic>) {
            Session.currentUser = data['user'] as Map<String, dynamic>;
          }
          await saveSession();
        }
        return true;
      }

      lastError = _extractMessage(result) ?? 'Gagal melengkapi profil.';
      return false;
    } catch (e) {
      lastError = 'Tidak dapat menghubungi backend ($baseUrl). Pastikan server berjalan.';
      return false;
    }
  }

  // Helper untuk mengekstrak pesan error ramah pengguna dari JSON response
  static String? _extractMessage(Map<String, dynamic> json) {
    if (json['errors'] is List && (json['errors'] as List).isNotEmpty) {
      return (json['errors'] as List).map((e) => e.toString()).join('\n');
    }
    if (json['message'] != null && json['message'].toString().trim().isNotEmpty) {
      return json['message'].toString().trim();
    }
    return null;
  }
}
