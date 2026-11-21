import 'package:dio/dio.dart';

import 'api_exception.dart';
import 'token_storage.dart';

/// Attaches the stored bearer token and reacts to a `401`, so no call site has to.
///
/// Set `extra[AuthInterceptor.authKey] = false` on a request to send it without a token.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.tokens, this.onUnauthorized});

  static const authKey = 'auth';

  final TokenStorage tokens;

  /// Called after a `401` for a token we sent; the stored token has already been cleared.
  final void Function()? onUnauthorized;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[authKey] != false) {
      final token = await tokens.read();
      if (token != null) options.headers['authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  // The client accepts every status, so a 401 arrives as a response, not as a DioException.
  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    if (response.statusCode == 401) await _onUnauthorized(response);
    handler.next(response);
  }

  Future<void> _onUnauthorized(Response<dynamic> response) async {
    final header = response.requestOptions.headers['authorization'];
    final sent = header is String && header.startsWith('Bearer ')
        ? header.substring(7)
        : null;
    if (sent == null) return;

    // SIGN_IN_REQUIRED means a valid guest token hit an account-only endpoint: keep it.
    final body = response.data;
    if (body is Map && body['code'] == ApiCode.signInRequired) return;

    // Also keep a token that was replaced while this request was in flight; it is not the one that failed.
    if (await tokens.read() != sent) return;
    await tokens.clear();
    onUnauthorized?.call();
  }
}
