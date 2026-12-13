import 'dart:convert';
import 'dart:io';

class HttpTransportResponse {
  HttpTransportResponse(this.statusCode, this.body);
  final int statusCode;
  final String body;
}

String defaultApiBaseUrl() {
  if (Platform.isAndroid) {
    return 'http://10.0.2.2:3001';
  }
  return 'http://localhost:3001';
}

Future<HttpTransportResponse> sendHttpRequest({
  required String method,
  required String url,
  required Map<String, String> headers,
  String? body,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.openUrl(method, Uri.parse(url));
    headers.forEach((k, v) => req.headers.set(k, v));
    if (body != null) {
      req.write(body);
    }
    final res = await req.close().timeout(const Duration(seconds: 30));
    final text = await utf8.decodeStream(res);
    return HttpTransportResponse(res.statusCode, text);
  } finally {
    client.close(force: true);
  }
}
