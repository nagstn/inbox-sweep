// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

class HttpTransportResponse {
  HttpTransportResponse(this.statusCode, this.body);
  final int statusCode;
  final String body;
}

String defaultApiBaseUrl() => 'http://localhost:3001';

Future<HttpTransportResponse> sendHttpRequest({
  required String method,
  required String url,
  required Map<String, String> headers,
  String? body,
}) {
  final completer = Completer<HttpTransportResponse>();
  final xhr = html.HttpRequest();
  xhr.open(method, url);
  xhr.timeout = 30000;

  headers.forEach((k, v) => xhr.setRequestHeader(k, v));

  xhr.onLoad.listen((_) {
    if (!completer.isCompleted) {
      completer.complete(
        HttpTransportResponse(xhr.status ?? 200, xhr.responseText ?? ''),
      );
    }
  });

  xhr.onError.listen((_) {
    if (!completer.isCompleted) {
      completer.completeError(Exception('Network error reaching $url'));
    }
  });

  xhr.onTimeout.listen((_) {
    if (!completer.isCompleted) {
      completer.completeError(Exception('Request timed out reaching $url'));
    }
  });

  xhr.send(body);
  return completer.future;
}
