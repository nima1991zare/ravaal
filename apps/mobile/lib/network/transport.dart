import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ravaal/network/api_config.dart';

class TransportRequest {
  const TransportRequest({
    required this.method,
    required this.uri,
    this.headers = const {},
    this.body,
  });

  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final String? body;
}

class TransportResponse {
  const TransportResponse(this.statusCode, this.body, this.headers);

  final int statusCode;
  final String body;
  final Map<String, String> headers;
}

abstract interface class HttpTransport {
  Future<TransportResponse> send(TransportRequest request);
}

class IoHttpTransport implements HttpTransport {
  IoHttpTransport({
    HttpClient? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? HttpClient();

  final HttpClient _client;
  final Duration timeout;

  @override
  Future<TransportResponse> send(TransportRequest request) async {
    final ioRequest = await _client
        .openUrl(request.method, request.uri)
        .timeout(timeout);
    request.headers.forEach(ioRequest.headers.set);
    if (request.body != null) ioRequest.write(request.body);
    final response = await ioRequest.close().timeout(timeout);
    final bytes = await response.fold<BytesBuilder>(
      BytesBuilder(),
      (builder, chunk) => builder..add(chunk),
    );
    final headers = <String, String>{};
    response.headers.forEach((name, values) {
      headers[name] = values.join(',');
    });
    return TransportResponse(
      response.statusCode,
      utf8.decode(bytes.takeBytes()),
      headers,
    );
  }
}

class ApiException implements Exception {
  const ApiException(this.statusCode, this.code, {this.retryAfter});

  final int statusCode;
  final String code;
  final Duration? retryAfter;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode, $code)';
}

class ApiClient {
  ApiClient(this.config, this.transport);

  final ApiConfig config;
  final HttpTransport transport;

  Future<Object?> request(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, String> headers = const {},
  }) async {
    final response = await transport.send(
      TransportRequest(
        method: method,
        uri: config.endpoint(path),
        headers: {
          'accept': 'application/json',
          if (body != null) 'content-type': 'application/json',
          ...headers,
        },
        body: body == null ? null : jsonEncode(body),
      ),
    );
    Object? decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw ApiException(response.statusCode, 'INVALID_SERVER_RESPONSE');
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final map = decoded is Map<String, Object?> ? decoded : null;
      final message = map?['message'];
      final code = message is List
          ? message.whereType<String>().firstOrNull ?? 'REQUEST_FAILED'
          : message?.toString() ?? 'REQUEST_FAILED';
      final retrySeconds = int.tryParse(response.headers['retry-after'] ?? '');
      throw ApiException(
        response.statusCode,
        code,
        retryAfter: retrySeconds == null
            ? null
            : Duration(seconds: retrySeconds),
      );
    }
    return decoded;
  }
}
