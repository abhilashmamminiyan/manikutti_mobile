import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Stateless Email OTP authentication against the existing Manikutti API.
///
/// Signing out clears only the local session token — SQLite data is NEVER wiped.
class AuthService extends ChangeNotifier {
  AuthService._();

  static final AuthService instance = AuthService._();

  static const String apiBaseUrl = 'https://manikutti.vercel.app';
  static const String _tokenKey = 'session_token';
  static const String _emailKey = 'user_email';

  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  String? _sessionToken;
  String? _userEmail;

  String? get sessionToken => _sessionToken;
  String? get userEmail => _userEmail;
  bool get isSignedIn =>
      _sessionToken != null &&
      _sessionToken!.isNotEmpty &&
      _userEmail != null &&
      _userEmail!.isNotEmpty;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    String? token;
    try {
      token = await _secureStorage.read(key: _tokenKey);
    } catch (_) {
      token = null;
    }
    token ??= prefs.getString(_tokenKey);
    final email = prefs.getString(_emailKey);

    _sessionToken = (token != null && token.isNotEmpty) ? token : null;
    _userEmail = (email != null && email.isNotEmpty) ? email : null;
    notifyListeners();
  }

  /// Requests a 6-digit OTP email. Returns the stateless verification token.
  Future<String> sendOtp(String rawEmail) async {
    final email = rawEmail.trim().toLowerCase();
    if (email.isEmpty || !email.contains('@')) {
      throw Exception('Enter a valid email address');
    }

    final response = await http.post(
      Uri.parse('$apiBaseUrl/api/auth/otp/send'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'clientType': 'mobile'}),
    );

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 || body['success'] != true) {
      throw Exception(body['error']?.toString() ?? 'Failed to send OTP');
    }
    return body['token'].toString();
  }

  /// Verifies the 6-digit OTP and persists the 90-day JWT session token.
  Future<void> verifyOtp({
    required String rawEmail,
    required String otp,
    required String verificationToken,
  }) async {
    final email = rawEmail.trim().toLowerCase();
    final response = await http.post(
      Uri.parse('$apiBaseUrl/api/auth/otp/verify'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'otp': otp.trim(),
        'token': verificationToken,
      }),
    );

    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200 || body['success'] != true) {
      throw Exception(body['error']?.toString() ?? 'Invalid or expired OTP');
    }

    final token = body['sessionToken'].toString();
    final confirmedEmail = (body['email']?.toString() ?? email).toLowerCase();

    _sessionToken = token;
    _userEmail = confirmedEmail;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    await prefs.setString(_emailKey, confirmedEmail);
    try {
      await _secureStorage.write(key: _tokenKey, value: token);
    } catch (_) {
      // SharedPreferences fallback already persisted the token.
    }
  }

  Future<void> signOut() async {
    _sessionToken = null;
    _userEmail = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_emailKey);
    try {
      await _secureStorage.delete(key: _tokenKey);
    } catch (_) {}
  }
}
