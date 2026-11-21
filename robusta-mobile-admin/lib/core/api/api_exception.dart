/// Machine-readable `code` values the admin routes send.
abstract final class ApiCode {
  /// A pending app order's two minutes ran out before anyone answered it.
  static const orderExpired = 'ORDER_EXPIRED';

  /// Accepting an app order: the shelf has fewer of a product than it asks
  /// for (docs/products.md). The message names what is short.
  static const outOfStock = 'OUT_OF_STOCK';

  /// Another screen moved the ticket first; the body carries it as it is now.
  static const orderChanged = 'ORDER_CHANGED';

  /// Client-side only: no response was received.
  static const network = 'NETWORK';
}

class ApiException implements Exception {
  ApiException({required this.message, this.statusCode, this.code, this.body});

  /// Already in the app's language: the server translates `error` from
  /// `Accept-Language`.
  final String message;
  final int? statusCode;
  final String? code;
  final Map<String, dynamic>? body;

  bool get isNetwork => code == ApiCode.network;
  bool get isUnauthorized => statusCode == 401;

  factory ApiException.fromResponse(int status, Object? data) {
    final map = data is Map<String, dynamic> ? data : null;
    return ApiException(
      statusCode: status,
      message: map?['error'] as String? ?? 'Request failed ($status)',
      code: map?['code'] as String?,
      body: map,
    );
  }

  @override
  String toString() =>
      'ApiException($statusCode${code != null ? ' $code' : ''}: $message)';
}
