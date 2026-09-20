import 'package:dio/dio.dart';

import 'api_config.dart';
import 'api_exception.dart';
import 'token_storage.dart';

typedef Json = Map<String, dynamic>;

class ApiClient {
  ApiClient({required this.tokens, Dio? dio, this.onUnauthorized})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: ApiConfig.baseUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 20),
              contentType: Headers.jsonContentType,
              // Handle every status ourselves so error bodies reach ApiException.
              validateStatus: (_) => true,
            ),
          );

  final Dio _dio;
  final TokenStorage tokens;

  /// Called after a `401` on an authenticated request; the stored token has already been cleared.
  final void Function()? onUnauthorized;

  Future<Json> get(String path, {Json? query, bool auth = true}) =>
      _send('GET', path, query: query, auth: auth);

  Future<Json> post(String path, {Object? body, bool auth = true}) =>
      _send('POST', path, body: body, auth: auth);

  Future<Json> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<Json> delete(String path) => _send('DELETE', path);

  Future<Json> _send(
    String method,
    String path, {
    Json? query,
    Object? body,
    bool auth = true,
  }) async {
    final token = auth ? await tokens.read() : null;
    final Response<Object?> res;
    try {
      res = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          headers: {if (token != null) 'authorization': 'Bearer $token'},
        ),
      );
    } on DioException catch (e) {
      throw ApiException(
        message: 'Could not reach the server. Check your connection.',
        code: ApiCode.network,
        statusCode: e.response?.statusCode,
      );
    }

    final status = res.statusCode ?? 0;
    if (status >= 200 && status < 300) {
      final data = res.data;
      return data is Json ? data : <String, dynamic>{};
    }

    if (status == 401 && token != null) {
      await tokens.clear();
      onUnauthorized?.call();
    }
    throw ApiException.fromResponse(
      status,
      res.data,
      retryAfterHeader: res.headers.value('retry-after'),
    );
  }
}
