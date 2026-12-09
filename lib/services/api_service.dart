import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart';
import 'crash_reporting_service.dart';
import 'feature_flag_service.dart';

/// Intercepts all outgoing ApiService HTTP requests to log 4xx/5xx responses and
/// network exceptions automatically to Crashlytics + Error Telemetry.
class _TelemetryHttpClient extends http.BaseClient {
  final http.Client _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    try {
      final streamed = await _inner.send(request);
      if (streamed.statusCode >= 400) {
        final bytes = await streamed.stream.toBytes();
        final snippet = utf8.decode(bytes, allowMalformed: true);
        unawaited(
          CrashReportingService.instance.recordApiFailure(
            method: request.method,
            endpoint: request.url.path,
            statusCode: streamed.statusCode,
            responseSnippet: snippet,
          ),
        );
        return http.StreamedResponse(
          Stream.value(bytes),
          streamed.statusCode,
          contentLength: bytes.length,
          request: streamed.request,
          headers: streamed.headers,
          isRedirect: streamed.isRedirect,
          persistentConnection: streamed.persistentConnection,
          reasonPhrase: streamed.reasonPhrase,
        );
      }
      return streamed;
    } catch (e, stack) {
      unawaited(
        CrashReportingService.instance.recordApiFailure(
          method: request.method,
          endpoint: request.url.path,
          error: e,
          stack: stack,
        ),
      );
      rethrow;
    }
  }
}

class ApiService {
  static final ApiService instance = ApiService._init();
  final _secureStorage = const FlutterSecureStorage();
  final _TelemetryHttpClient _http = _TelemetryHttpClient();

  static const String _defaultBaseUrl =
      'https://manikutti.vercel.app'; // Default to Vercel production deployment.

  ApiService._init();

  Future<String> getBaseUrl() async {
    if (!kDebugMode) {
      return _defaultBaseUrl;
    }
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('api_base_url') ?? _defaultBaseUrl;
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    String formattedUrl = url.trim();
    if (formattedUrl.isNotEmpty &&
        !formattedUrl.startsWith('http://') &&
        !formattedUrl.startsWith('https://')) {
      final isLocal =
          formattedUrl.contains('localhost') ||
          formattedUrl.startsWith('192.168.') ||
          formattedUrl.startsWith('10.') ||
          formattedUrl.startsWith('127.0.0.1');
      formattedUrl = isLocal ? 'http://$formattedUrl' : 'https://$formattedUrl';
    }
    await prefs.setString('api_base_url', formattedUrl);
  }

  Future<void> saveSessionToken(String token) async {
    try {
      await _secureStorage.write(key: 'session_token', value: token);
    } catch (e) {
      print('Error writing session token to secure storage: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('session_token', token);
  }

  Future<String?> getSessionToken() async {
    final prefs = await SharedPreferences.getInstance();
    final tokenFromPrefs = prefs.getString('session_token');
    if (tokenFromPrefs != null && tokenFromPrefs.isNotEmpty) {
      return tokenFromPrefs;
    }
    try {
      final token = await _secureStorage.read(key: 'session_token');
      if (token != null && token.isNotEmpty) return token;
    } catch (e) {
      print('Error reading session token from secure storage: $e');
    }
    return null;
  }

  Future<void> saveUserEmail(String email) async {
    try {
      await _secureStorage.write(key: 'user_email', value: email);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_email', email);
    unawaited(CrashReportingService.instance.setUserContext(email: email));
  }

  Future<String?> getUserEmail() async {
    final prefs = await SharedPreferences.getInstance();
    final emailFromPrefs = prefs.getString('user_email');
    if (emailFromPrefs != null && emailFromPrefs.isNotEmpty) {
      return emailFromPrefs;
    }
    try {
      return await _secureStorage.read(key: 'user_email');
    } catch (_) {
      return null;
    }
  }

  Future<void> saveMemberNickname(String nickname) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('member_nickname', nickname.trim());
  }

  Future<String?> getMemberNickname() async {
    final prefs = await SharedPreferences.getInstance();
    final nick = prefs.getString('member_nickname');
    if (nick != null && nick.isNotEmpty) return nick;
    final email = await getUserEmail();
    if (email != null && email.isNotEmpty) {
      return email.split('@').first;
    }
    return null;
  }

  Future<void> savePin(String pin) async {
    try {
      await _secureStorage.write(key: 'app_lock_pin', value: pin);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('app_lock_pin', pin);
    await prefs.setBool('app_lock_enabled', true);
  }

  Future<String?> getPin() async {
    final prefs = await SharedPreferences.getInstance();
    final pinFromPrefs = prefs.getString('app_lock_pin');
    if (pinFromPrefs != null && pinFromPrefs.length == 4) {
      return pinFromPrefs;
    }
    try {
      return await _secureStorage.read(key: 'app_lock_pin');
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasPin() async {
    final prefs = await SharedPreferences.getInstance();
    final lockEnabled = prefs.getBool('app_lock_enabled') ?? true;
    if (!lockEnabled) return false;
    final pin = await getPin();
    return pin != null && pin.length == 4;
  }

  Future<void> clearPin() async {
    try {
      await _secureStorage.delete(key: 'app_lock_pin');
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('app_lock_pin');
    await prefs.setBool('app_lock_enabled', false);
  }

  Future<void> clearSession() async {
    try {
      await _secureStorage.delete(key: 'session_token');
      await _secureStorage.delete(key: 'user_email');
      await _secureStorage.delete(key: 'app_lock_pin');
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_email');
    await prefs.remove('session_token');
    await prefs.remove('family_code');
    await prefs.remove('app_lock_pin');
    await prefs.remove('app_lock_enabled');
    await prefs.remove('last_app_paused_epoch_ms');
    await FeatureFlagService.instance.clear();
  }

  Future<void> clearAuth() async {
    await clearSession();
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await getSessionToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  // --- Auth Flow ---
  Future<String?> sendOTP(String email) async {
    final baseUrl = await getBaseUrl();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/auth/otp/send'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'clientType': 'mobile'}),
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return body['token']; // Returns the verification token
      } else {
        throw Exception(body['error'] ?? 'Failed to send OTP');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> verifyOTP(
    String email,
    String otp,
    String verificationToken,
  ) async {
    final baseUrl = await getBaseUrl();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/auth/otp/verify'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'otp': otp,
          'token': verificationToken,
        }),
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        await saveSessionToken(body['sessionToken']);
        await saveUserEmail(email);
        return true;
      } else {
        throw Exception(body['error'] ?? 'OTP verification failed');
      }
    } catch (e) {
      rethrow;
    }
  }

  /// Quick sign-in using an Admin-generated Family Access Code (no Email OTP).
  Future<Map<String, dynamic>> loginWithFamilyCode(String accessCode) async {
    final baseUrl = await getBaseUrl();
    final response = await _http.post(
      Uri.parse('$baseUrl/api/auth/member-code'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'accessCode': accessCode.trim()}),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode == 200 && body['success'] == true) {
      final token = body['sessionToken']?.toString() ?? '';
      final email = body['email']?.toString() ?? '';
      final nickname = body['nickname']?.toString() ?? '';
      final familyCode = body['familyCode']?.toString() ?? '';

      await saveSessionToken(token);
      if (email.isNotEmpty) await saveUserEmail(email);
      if (nickname.isNotEmpty) await saveMemberNickname(nickname);
      if (familyCode.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_family_code', familyCode);
      }
      // Hydrate permissions immediately so Basic/Member UI switches cleanly
      await getFamilyInfo();
      return body;
    } else {
      throw Exception(body['error'] ?? 'Invalid family access code');
    }
  }

  // --- Family Membership check & Info ---
  Future<Map<String, dynamic>?> getFamilyInfo() async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/family'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body['familyCode'] != null) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('family_code', body['familyCode']);
          unawaited(
            CrashReportingService.instance.setUserContext(
              familyCode: body['familyCode'].toString(),
            ),
          );
        }
        if (body is Map<String, dynamic> && body['role'] != null) {
          await FeatureFlagService.instance.updateFromServer(
            roleName: body['role'].toString(),
            permissions: body['permissions'] is Map<String, dynamic>
                ? body['permissions'] as Map<String, dynamic>
                : null,
            aiEnabled: body['aiEnabled'] is bool
                ? body['aiEnabled'] as bool
                : null,
          );
        }
        return body;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<String?> getCachedFamilyCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('family_code');
  }

  // --- Transactions Sheet Access ---
  Future<List<dynamic>> fetchTransactions(String sheetName) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/expense?sheetName=$sheetName'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['expenses'] ?? [];
      } else {
        throw Exception('Failed to fetch expenses: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> createTransaction({
    required String sheetName,
    required Map<String, dynamic> expense,
    String? familyCode,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/expense'),
        headers: headers,
        body: jsonEncode({
          'sheetName': sheetName,
          'expense': expense,
          if (familyCode != null) 'familyCode': familyCode,
        }),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> batchCreateTransactions({
    required String sheetName,
    required List<Map<String, dynamic>> expenses,
    String? familyCode,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/expense'),
        headers: headers,
        body: jsonEncode({
          'sheetName': sheetName,
          'expenses': expenses,
          if (familyCode != null) 'familyCode': familyCode,
        }),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      print('Error in batchCreateTransactions: $e');
      return false;
    }
  }

  Future<bool> deleteTransaction({
    required int id,
    String sheetName = 'Personal_Expenses',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.delete(
        Uri.parse('$baseUrl/api/sheets/expense?id=$id&sheetName=$sheetName'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateExpenseByDate({
    required String originalDate,
    required Map<String, dynamic> expense,
    String sheetName = 'Personal_Expenses',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.put(
        Uri.parse('$baseUrl/api/sheets/expense'),
        headers: headers,
        body: jsonEncode({
          'originalDate': originalDate,
          'sheetName': sheetName,
          'date': expense['date'],
          'amount': expense['amount'],
          'category': expense['category'],
          'note': expense['note'] ?? '',
          'isPaid': expense['isPaid'] ?? true,
          'type': expense['type'] ?? 'Expense',
          'bankAccount': expense['bankAccount'] ?? 'Canara Bank',
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> assignMemberRole({
    required String targetEmail,
    required String roleName,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/roles'),
        headers: headers,
        body: jsonEncode({
          'action': 'assignMemberRole',
          'targetEmail': targetEmail.trim().toLowerCase(),
          'roleName': roleName.trim(),
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deleteExpenseByDate({
    required String date,
    String sheetName = 'Personal_Expenses',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final encodedDate = Uri.encodeComponent(date);
      final response = await _http.delete(
        Uri.parse(
          '$baseUrl/api/sheets/expense?date=$encodedDate&sheetName=$sheetName',
        ),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<int> deleteLastTransactions({
    int count = 1,
    String sheetName = 'Personal_Expenses',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.delete(
        Uri.parse(
          '$baseUrl/api/sheets/expense?action=delete_last&count=$count&sheetName=$sheetName',
        ),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return (body['deletedCount'] as num?)?.toInt() ?? 0;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  Future<Map<String, dynamic>> parseBankStatement({
    required List<int> fileBytes,
    required String fileName,
    String? mimeType,
    String? textContent,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final base64Content = base64Encode(fileBytes);
      final payload = <String, dynamic>{
        'fileBase64': base64Content,
        'fileName': fileName,
        'mimeType':
            mimeType ??
            (fileName.toLowerCase().endsWith('.pdf')
                ? 'application/pdf'
                : 'text/csv'),
      };
      if (textContent != null && textContent.trim().isNotEmpty) {
        payload['textContent'] = textContent;
      }
      final response = await _http.post(
        Uri.parse('$baseUrl/api/statement/parse'),
        headers: headers,
        body: jsonEncode(payload),
      );

      final body = jsonDecode(response.body);
      if (response.statusCode == 200 && body['success'] == true) {
        return {
          'success': true,
          'transactions': body['transactions'] ?? [],
          'count': body['count'] ?? 0,
        };
      } else {
        return {
          'success': false,
          'error': body['error'] ?? 'Failed to parse statement',
          'transactions': [],
        };
      }
    } catch (e) {
      return {'success': false, 'error': e.toString(), 'transactions': []};
    }
  }

  Future<bool> acceptInvitation(String token) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/family'),
        headers: headers,
        body: jsonEncode({'action': 'accept', 'token': token}),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateMember({
    required String targetEmail,
    String? nickname,
    double? baseSalary,
    double? currentSalary,
    double? monthlyIncome,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/family'),
        headers: headers,
        body: jsonEncode({
          'action': 'updateMember',
          'targetEmail': targetEmail,
          if (nickname != null) 'nickname': nickname,
          if (baseSalary != null) 'baseSalary': baseSalary,
          if (currentSalary != null) 'currentSalary': currentSalary,
          if (monthlyIncome != null) 'monthlyIncome': monthlyIncome,
        }),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<List<dynamic>> fetchMonthlyExpenses(String familyCode) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/monthly?familyCode=$familyCode'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['items'] ?? [];
      } else {
        throw Exception(
          'Failed to fetch monthly expenses: ${response.statusCode}',
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> markMonthlyExpensePaid(
    int id,
    String paidDate, {
    bool logToFamily = false,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.patch(
        Uri.parse('$baseUrl/api/sheets/monthly'),
        headers: headers,
        body: jsonEncode({
          'id': id,
          'paidDate': paidDate,
          'logToFamily': logToFamily,
        }),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // --- Family Inter-Member Pool Transfers ---
  Future<List<dynamic>> fetchFamilyTransfers(String familyCode) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/transfers?familyCode=$familyCode'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['items'] ?? [];
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<bool> createFamilyTransfer({
    required String fromMember,
    required String toMember,
    required double amount,
    String note = '',
    required String familyCode,
    String? date,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/transfers'),
        headers: headers,
        body: jsonEncode({
          'date': date ?? DateTime.now().toUtc().toIso8601String(),
          'fromMember': fromMember,
          'toMember': toMember,
          'amount': amount,
          'note': note,
          'familyCode': familyCode,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteFamilyTransfer(int id) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.delete(
        Uri.parse('$baseUrl/api/sheets/transfers?id=$id'),
        headers: headers,
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<bool> addMonthlyExpense({
    required String familyCode,
    required String title,
    required double amount,
    required int dueDay,
    String assignedTo = 'Family',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/monthly'),
        headers: headers,
        body: jsonEncode({
          'familyCode': familyCode,
          'title': title,
          'amount': amount,
          'dueDay': dueDay,
          'assignedTo': assignedTo,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateMonthlyExpense({
    required int id,
    required String title,
    required double amount,
    required int dueDay,
    required String status,
    String assignedTo = 'Family',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.put(
        Uri.parse('$baseUrl/api/sheets/monthly'),
        headers: headers,
        body: jsonEncode({
          'id': id,
          'title': title,
          'amount': amount,
          'dueDay': dueDay,
          'status': status,
          'assignedTo': assignedTo,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deleteMonthlyExpense(int id) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.delete(
        Uri.parse('$baseUrl/api/sheets/monthly?id=$id'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<List<dynamic>> fetchNotifications(String familyCode) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/notifications?familyCode=$familyCode'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['notifications'] ?? [];
      } else {
        throw Exception(
          'Failed to fetch notifications: ${response.statusCode}',
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  // --- Personal Utilities ---
  Future<List<dynamic>> fetchUtilities() async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/utilities'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['items'] ?? [];
      } else {
        throw Exception('Failed to fetch utilities: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> addUtility(Map<String, dynamic> utility) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/utilities'),
        headers: headers,
        body: jsonEncode(utility),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> markUtilityPaid(int id, String paidDate, bool logExpense) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.patch(
        Uri.parse('$baseUrl/api/sheets/utilities'),
        headers: headers,
        body: jsonEncode({
          'id': id,
          'paidDate': paidDate,
          'logExpense': logExpense,
        }),
      );

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // --- EMI & Loans Access ---
  Future<List<dynamic>> fetchEmiBills(String familyCode) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/emi?familyCode=$familyCode'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['items'] ?? [];
      } else {
        throw Exception('Failed to fetch EMI bills: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> createEmiBill(Map<String, dynamic> data) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/emi'),
        headers: headers,
        body: jsonEncode(data),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateEmiBillStatus({
    required int id,
    required String status,
    required int paidMonths,
    required String dueDate,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.patch(
        Uri.parse('$baseUrl/api/sheets/emi'),
        headers: headers,
        body: jsonEncode({
          'id': id,
          'status': status,
          'paidMonths': paidMonths,
          'dueDate': dueDate,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>> fetchLoansData(
    String familyCode, {
    String? monthKey,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final queryMonth = monthKey != null ? '&monthKey=$monthKey' : '';
      final response = await _http.get(
        Uri.parse(
          '$baseUrl/api/sheets/loans?familyCode=$familyCode$queryMonth',
        ),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body;
      } else {
        throw Exception('Failed to fetch loans data: ${response.statusCode}');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> confirmEmiMonthlyTracking({
    required String familyCode,
    required String monthKey,
    required String loanKey,
    bool? paidToPayer,
    bool? sharedWithRecipient,
    bool? autoSmsDetected,
    double? logAmount,
    String? note,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/loans'),
        headers: headers,
        body: jsonEncode({
          'action': 'confirmMonthlyTracking',
          'familyCode': familyCode,
          'monthKey': monthKey,
          'loanKey': loanKey,
          if (paidToPayer != null) 'paidToPayer': paidToPayer,
          if (sharedWithRecipient != null)
            'sharedWithRecipient': sharedWithRecipient,
          if (autoSmsDetected != null) 'autoSmsDetected': autoSmsDetected,
          if (logAmount != null) 'logAmount': logAmount,
          if (note != null) 'note': note,
        }),
      );
      return response.statusCode == 200;
    } catch (e) {
      debugPrint('[ApiService] confirmEmiMonthlyTracking error: $e');
      return false;
    }
  }

  Future<bool> createLoan({
    required String loanName,
    required double amount,
    required double monthlyEMI,
    required String assignedTo,
    required String familyCode,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/loans'),
        headers: headers,
        body: jsonEncode({
          'action': 'addLoan',
          'loanName': loanName,
          'amount': amount,
          'monthlyEMI': monthlyEMI,
          'assignedTo': assignedTo,
          'familyCode': familyCode,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> createLoanExpense({
    required String loanName,
    required String familyCode,
    required Map<String, dynamic> expense,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/loans'),
        headers: headers,
        body: jsonEncode({
          'action': 'addLoanExpense',
          'loanName': loanName,
          'familyCode': familyCode,
          'expense': expense,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // --- Home Loan Access ---
  Future<List<dynamic>> fetchHomeLoanHistory(String familyCode) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/home-loan?familyCode=$familyCode'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['items'] ?? [];
      } else {
        throw Exception(
          'Failed to fetch home loan history: ${response.statusCode}',
        );
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> addHomeLoanRepayment({
    required String date,
    required double totalPayment,
    required double principal,
    required double interest,
    required double balance,
    required String familyCode,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/home-loan'),
        headers: headers,
        body: jsonEncode({
          'date': date,
          'totalPayment': totalPayment,
          'principal': principal,
          'interest': interest,
          'balance': balance,
          'familyCode': familyCode,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateHomeLoanRepayment({
    required int id,
    required String date,
    required double totalPayment,
    required double principal,
    required double interest,
    required double balance,
    required String familyCode,
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.put(
        Uri.parse('$baseUrl/api/sheets/home-loan'),
        headers: headers,
        body: jsonEncode({
          'id': id,
          'date': date,
          'totalPayment': totalPayment,
          'principal': principal,
          'interest': interest,
          'balance': balance,
          'familyCode': familyCode,
        }),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deleteHomeLoanRepayment(int id, {String? date}) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final uri = Uri.parse('$baseUrl/api/sheets/home-loan').replace(
        queryParameters: {
          'id': id.toString(),
          if (date != null && date.isNotEmpty) 'date': date,
        },
      );
      final response = await _http.delete(uri, headers: headers);
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // --- Mobile Recharges API ---

  Future<List<dynamic>> fetchMobileRecharges() async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/sheets/mobile-recharges'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['items'] ?? [];
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<bool> addMobileRecharge(Map<String, dynamic> recharge) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/sheets/mobile-recharges'),
        headers: headers,
        body: jsonEncode(recharge),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateMobileRecharge(Map<String, dynamic> recharge) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.put(
        Uri.parse('$baseUrl/api/sheets/mobile-recharges'),
        headers: headers,
        body: jsonEncode(recharge),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deleteMobileRecharge(int id) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.delete(
        Uri.parse('$baseUrl/api/sheets/mobile-recharges?id=$id'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Fetches AI Financial Advisor advice in Malayalam based on user expenses
  Future<Map<String, dynamic>?> getAiExpenseAdvice({
    String sheetName = 'Personal_Expenses',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.get(
        Uri.parse('$baseUrl/api/ai/expense-advisor?sheetName=$sheetName'),
        headers: headers,
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
      } catch (_) {}
      return {
        'success': false,
        'error': 'സെർവർ പിശക് സംഭവിച്ചു (${response.statusCode})',
      };
    } catch (e) {
      return {'success': false, 'error': 'ഇന്റർനെറ്റ് കണക്ഷൻ പരിശോധിക്കുക.'};
    }
  }

  /// Parses a natural speech or voice transcript (in English, Malayalam, or Manglish)
  /// using the Gemini AI endpoint (/api/ai/voice-expense).
  Future<Map<String, dynamic>?> parseVoiceExpense({
    required String query,
    String defaultBank = 'Canara Bank',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/ai/voice-expense'),
        headers: headers,
        body: jsonEncode({'query': query, 'defaultBank': defaultBank}),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      print('Error calling /api/ai/voice-expense: $e');
      return null;
    }
  }

  /// Sends FCM device token to backend Firestore `users/{email}.fcmTokens`.
  Future<bool> registerFcmToken(String fcmToken) async {
    if (fcmToken.trim().isEmpty) return false;
    final token = await getSessionToken();
    if (token == null || token.isEmpty) return false;

    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/notifications/register-token'),
        headers: headers,
        body: jsonEncode({'fcmToken': fcmToken.trim()}),
      );
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        return body['success'] == true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Calls Gemini Flash Lite on the server to extract transaction fields
  /// from payment screenshots (sending OCR text first; image only as fallback).
  Future<Map<String, dynamic>?> extractScreenshotWithAi({
    required String ocrText,
    String? imageBase64,
    String mimeType = 'image/jpeg',
  }) async {
    final baseUrl = await getBaseUrl();
    final headers = await _getHeaders();
    try {
      final response = await _http.post(
        Uri.parse('$baseUrl/api/ai/extract-screenshot'),
        headers: headers,
        body: jsonEncode({
          'ocrText': ocrText,
          if (imageBase64 != null && imageBase64.isNotEmpty)
            'imageBase64': imageBase64,
          'mimeType': mimeType,
        }),
      );
      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
