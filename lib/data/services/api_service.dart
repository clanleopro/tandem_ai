import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:get/get.dart';

enum ApiErrorType { timeout, connection, http, unknown }

class ApiService extends GetxService {
  static const Duration _defaultTimeout = Duration(seconds: 30);

  final GetConnect _client;
  final GetConnect Function()? _customClientFactory;
  final String _baseUrl;
  final Set<GetConnect> _ownedCustomClients = <GetConnect>{};
  String? _token;

  ApiService({
    String? baseUrl,
    GetConnect? client,
    GetConnect Function()? customClientFactory,
  }) : _client = client ?? GetConnect(),
       _customClientFactory = customClientFactory,
       _baseUrl = (baseUrl ?? dotenv.env['API_BASE_URL'] ?? '')
           .trim()
           .replaceAll(RegExp(r'/+$'), '') {
    final uri = Uri.tryParse(_baseUrl);
    if (_baseUrl.isEmpty ||
        uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw StateError(
        'Set a valid API_BASE_URL in .env and load it before creating ApiService.',
      );
    }
    _client.httpClient.baseUrl = _baseUrl;
    _client.httpClient.timeout = _defaultTimeout;
  }

  void setToken(String token) => _token = token.trim();
  void clearToken() => _token = null;
  bool get hasToken => _token?.isNotEmpty ?? false;
  String? get token => _token;

  /// Hook invoked when an authenticated request receives a 401 Unauthorized response.
  /// Supplies the token that was used for the request so callers can verify it matches
  /// the active token before clearing any newer login.
  void Function(String tokenUsed)? onUnauthorized;

  /// Also usable by existing multipart/http services that need this session.
  Map<String, String> get authHeaders => {
    'Accept': 'application/json',
    if (hasToken) 'Authorization': 'Bearer $_token',
  };

  Map<String, String> _headers(Map<String, String>? headers) => {
    ...authHeaders,
    ...?headers,
  };
  String _path(String endpoint) =>
      '/${endpoint.replaceFirst(RegExp(r'^/+'), '')}';

  Future<dynamic> get(
    String endpoint, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
  }) => _requestWithClient(
    timeout: timeout,
    request: (client) => client.get<dynamic>(
      _path(endpoint),
      query: query,
      headers: _headers(headers),
    ),
  );

  Future<dynamic> post(
    String endpoint, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) => _request(
    () => _client.post<dynamic>(
      _path(endpoint),
      body,
      query: query,
      headers: _headers(headers),
      contentType: 'application/json',
    ),
  );

  Future<dynamic> update(
    String endpoint, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) => _request(
    () => _client.put<dynamic>(
      _path(endpoint),
      body,
      query: query,
      headers: _headers(headers),
      contentType: 'application/json',
    ),
  );

  Future<dynamic> patch(
    String endpoint, {
    dynamic body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) => _request(
    () => _client.patch<dynamic>(
      _path(endpoint),
      body,
      query: query,
      headers: _headers(headers),
      contentType: 'application/json',
    ),
  );

  Future<dynamic> delete(
    String endpoint, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) => _request(
    () => _client.delete<dynamic>(
      _path(endpoint),
      query: query,
      headers: _headers(headers),
    ),
  );

  Future<dynamic> postFormData(
    String endpoint, {
    required Map<String, dynamic> fields,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
  }) => _requestWithClient(
    timeout: timeout,
    request: (client) => client.post<dynamic>(
      _path(endpoint),
      FormData(fields),
      query: query,
      headers: _headers(headers),
    ),
  );

  Future<dynamic> putFormData(
    String endpoint, {
    required Map<String, dynamic> fields,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Duration? timeout,
  }) => _requestWithClient(
    timeout: timeout,
    request: (client) => client.put<dynamic>(
      _path(endpoint),
      FormData(fields),
      query: query,
      headers: _headers(headers),
    ),
  );

  Future<dynamic> _requestWithClient({
    required Duration? timeout,
    required Future<Response<dynamic>> Function(GetConnect client) request,
  }) async {
    if (timeout == null) {
      return _request(() => request(_client));
    }
    final customClient = _customClientFactory?.call() ?? GetConnect();
    customClient.httpClient.baseUrl = _baseUrl;
    customClient.httpClient.timeout = timeout;
    _ownedCustomClients.add(customClient);
    try {
      return await _request(() => request(customClient), timeout: timeout);
    } finally {
      _ownedCustomClients.remove(customClient);
      customClient.dispose();
    }
  }

  Future<dynamic> _request(
    Future<Response<dynamic>> Function() request, {
    Duration? timeout,
  }) async {
    final tokenUsed = _token;
    final Response<dynamic> response;
    try {
      final future = request();
      response = timeout != null ? await future.timeout(timeout) : await future;
    } on TimeoutException {
      throw const ApiException(
        'The request timed out. Please try again.',
        errorType: ApiErrorType.timeout,
      );
    } catch (_) {
      throw const ApiException(
        'Unable to connect to the server. Please try again.',
        errorType: ApiErrorType.connection,
      );
    }
    final statusCode = response.statusCode;
    if (statusCode == null || statusCode <= 0) {
      final statusText = (response.statusText ?? '').toLowerCase();
      if (statusText.contains('timeout') || statusText.contains('timed out')) {
        throw const ApiException(
          'The request timed out. Please try again.',
          errorType: ApiErrorType.timeout,
        );
      }
      throw const ApiException(
        'Unable to connect to the server. Please try again.',
        errorType: ApiErrorType.connection,
      );
    }
    dynamic body = response.body;
    if (body is String && body.trim().isNotEmpty) {
      try {
        body = jsonDecode(body);
      } on FormatException {
        /* Retain plain text. */
      }
    }
    if (statusCode >= 200 && statusCode < 300) return body;

    // Handle authenticated 401 responses by notifying the session handler.
    if (statusCode == 401 && tokenUsed != null && tokenUsed.isNotEmpty) {
      onUnauthorized?.call(tokenUsed);
    }

    final message = body is Map ? body['message'] : null;
    throw ApiException(
      message is String && message.trim().isNotEmpty
          ? message
          : 'Request failed (HTTP $statusCode).',
      statusCode: statusCode,
      data: body,
      errorType: ApiErrorType.http,
    );
  }

  @override
  void onClose() {
    for (final client in _ownedCustomClients.toList()) {
      client.dispose();
    }
    _ownedCustomClients.clear();
    _client.dispose();
    super.onClose();
  }
}

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic data;
  final ApiErrorType errorType;

  const ApiException(
    this.message, {
    this.statusCode,
    this.data,
    ApiErrorType? errorType,
  }) : errorType =
           errorType ??
           (statusCode != null ? ApiErrorType.http : ApiErrorType.unknown);

  bool get isTimeout => errorType == ApiErrorType.timeout;
  bool get isConnectionError => errorType == ApiErrorType.connection;
  bool get isHttpError => errorType == ApiErrorType.http;

  @override
  String toString() => message;
}
