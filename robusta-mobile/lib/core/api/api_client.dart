import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../i18n/app_lang.dart';
import '../i18n/strings.dart';
import 'api_config.dart';
import 'api_exception.dart';
import 'auth_interceptor.dart';
import 'token_storage.dart';

typedef Json = Map<String, dynamic>;

class ApiClient {
  ApiClient({
    required this.tokens,
    Dio? dio,
    this.onUnauthorized,
    this.onProfileIncomplete,
    this.language,
  }) : _dio =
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
           ) {
    _dio.interceptors.add(
      AuthInterceptor(tokens: tokens, onUnauthorized: onUnauthorized),
    );
    // Read per request, so a language switch applies to the very next call.
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final lang = language?.call();
          if (lang != null) options.headers['accept-language'] = lang;
          handler.next(options);
        },
      ),
    );
    // Debug builds only. Headers stay out of the log so the bearer token is never printed.
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          requestHeader: false,
          responseHeader: false,
          requestBody: true,
          responseBody: true,
          logPrint: (o) => debugPrint(o.toString()),
        ),
      );
    }
  }

  final Dio _dio;
  final TokenStorage tokens;

  /// Called after a `401` on an authenticated request; the stored token has already been cleared.
  final void Function()? onUnauthorized;

  /// Called after a `403 PROFILE_INCOMPLETE` on any call, so the app falls back to the profile
  /// screen without every cart/order call site having to check for it.
  final void Function()? onProfileIncomplete;

  /// The `Accept-Language` for each request (`uz`, `ru` or `en`): the server writes its
  /// `error` texts and the OTP SMS in it. Without one the server answers in English.
  final String Function()? language;

  Future<Json> get(String path, {Json? query, bool auth = true}) =>
      _send('GET', path, query: query, auth: auth);

  Future<Json> post(String path, {Object? body, bool auth = true}) =>
      _send('POST', path, body: body, auth: auth);

  Future<Json> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  /// `DELETE /push/token` carries a body (the device id), so this takes one too.
  Future<Json> delete(String path, {Object? body}) =>
      _send('DELETE', path, body: body);

  Future<Json> _send(
    String method,
    String path, {
    Json? query,
    Object? body,
    bool auth = true,
  }) async {
    final Response<Object?> res;
    try {
      res = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          extra: {AuthInterceptor.authKey: auth},
        ),
      );
    } on DioException catch (e) {
      throw ApiException(
        message: S(AppLang.parse(language?.call()) ?? AppLang.en).networkError,
        code: ApiCode.network,
        statusCode: e.response?.statusCode,
      );
    }

    final status = res.statusCode ?? 0;
    if (status >= 200 && status < 300) {
      final data = res.data;
      return data is Json ? data : <String, dynamic>{};
    }

    final exception = ApiException.fromResponse(
      status,
      res.data,
      retryAfterHeader: res.headers.value('retry-after'),
    );
    if (exception.code == ApiCode.profileIncomplete) {
      onProfileIncomplete?.call();
    }
    throw exception;
  }
}
