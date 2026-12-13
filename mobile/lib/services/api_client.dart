import 'dart:convert';

import '../models/email_models.dart';
import 'http_transport.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({String? baseUrl}) : baseUrl = baseUrl ?? defaultBaseUrl();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  String baseUrl;
  String? sessionId;

  static String defaultBaseUrl() {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    return defaultApiBaseUrl();
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (sessionId != null && sessionId!.isNotEmpty) 'x-session-id': sessionId!,
    };

    try {
      final res = await sendHttpRequest(
        method: method,
        url: '$baseUrl$path',
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      );

      final Map<String, dynamic> data =
          res.body.isNotEmpty ? jsonDecode(res.body) as Map<String, dynamic> : {};

      if (res.statusCode >= 400) {
        throw ApiException(
          data['error'] as String? ?? 'Request failed (${res.statusCode})',
          statusCode: res.statusCode,
        );
      }
      return data;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(
        'Cannot reach backend at $baseUrl ($e). Ensure the Node.js server is running.',
      );
    }
  }

  Future<ProviderDetection> detectProvider(String email) async {
    final data = await _request('POST', '/api/providers/detect', body: {'email': email});
    return ProviderDetection.fromJson(data);
  }

  Future<Map<String, dynamic>> connect({
    required String email,
    String? password,
    String? host,
    int? port,
    bool? secure,
    bool allowSelfSigned = false,
    bool demo = false,
  }) async {
    final data = await _request(
      'POST',
      '/api/auth/connect',
      body: {
        'email': email,
        if (password != null) 'password': password,
        if (host != null && host.isNotEmpty) 'host': host,
        if (port != null) 'port': port,
        if (secure != null) 'secure': secure,
        if (allowSelfSigned) 'allowSelfSigned': true,
        'demo': demo,
      },
    );
    sessionId = data['sessionId'] as String?;
    return data;
  }

  Future<void> disconnect() async {
    if (sessionId == null) return;
    try {
      await _request('POST', '/api/auth/disconnect');
    } finally {
      sessionId = null;
    }
  }

  Future<ScanResult> scanInbox({int limit = 200, String folder = 'INBOX'}) async {
    final data = await _request('GET', '/api/emails/scan?limit=$limit&folder=$folder');
    return ScanResult.fromJson(data);
  }

  Future<int> bulkAction({
    required String action,
    required List<String> senderEmails,
    String folder = 'INBOX',
  }) async {
    final data = await _request(
      'POST',
      '/api/emails/bulk-action',
      body: {
        'action': action,
        'senderEmails': senderEmails,
        'folder': folder,
      },
    );
    return (data['affectedCount'] as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> unsubscribe(String senderEmail) async {
    return _request(
      'POST',
      '/api/emails/unsubscribe',
      body: {'senderEmail': senderEmail},
    );
  }
}
