import '../../data/models/cart.dart';

/// Machine-readable `code` values from docs/mobile-api.md.
abstract final class ApiCode {
  static const otpIncorrect = 'OTP_INCORRECT';
  static const otpExpired = 'OTP_EXPIRED';
  static const profileIncomplete = 'PROFILE_INCOMPLETE';

  /// `401` on an account-only endpoint reached with a guest token. The guest token is still good.
  static const signInRequired = 'SIGN_IN_REQUIRED';
  static const nameRequired = 'NAME_REQUIRED';
  static const cartEmpty = 'CART_EMPTY';
  static const cartChanged = 'CART_CHANGED';
  static const branchClosed = 'BRANCH_CLOSED';
  static const branchUnavailable = 'BRANCH_UNAVAILABLE';

  /// `PUT /cart/branch`: the branch id does not exist or was archived.
  static const branchNotFound = 'BRANCH_NOT_FOUND';

  /// `POST /orders`: the cart has no branch chosen yet.
  static const branchRequired = 'BRANCH_REQUIRED';

  /// `PUT /cart`: a line's `sizeId` is not a size the item is sold in now.
  static const invalidSize = 'INVALID_SIZE';

  /// `POST /orders`: the chosen pickup time can't be used (passed, after closing).
  static const pickupInvalid = 'PICKUP_INVALID';

  /// Client-side only: no response was received.
  static const network = 'NETWORK';
}

class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.retryAfterSec,
    this.attemptsLeft,
    this.cart,
  });

  final String message;
  final int? statusCode;
  final String? code;

  /// Present on `429`; from the body or the `Retry-After` header.
  final int? retryAfterSec;

  /// Present on `OTP_INCORRECT`.
  final int? attemptsLeft;

  /// Present on `CART_CHANGED` when an item became unavailable.
  final Cart? cart;

  bool get isNetwork => code == ApiCode.network;
  bool get isUnauthorized => statusCode == 401;
  bool get isRateLimited => statusCode == 429;

  factory ApiException.fromResponse(
    int status,
    Object? body, {
    String? retryAfterHeader,
  }) {
    final map = body is Map<String, dynamic> ? body : const <String, dynamic>{};
    final cart = map['cart'];
    return ApiException(
      statusCode: status,
      message: map['error'] as String? ?? 'Request failed ($status)',
      code: map['code'] as String?,
      retryAfterSec:
          (map['retryAfterSec'] as num?)?.toInt() ??
          int.tryParse(retryAfterHeader ?? ''),
      attemptsLeft: (map['attemptsLeft'] as num?)?.toInt(),
      cart: cart is Map<String, dynamic> ? Cart.fromJson(cart) : null,
    );
  }

  @override
  String toString() =>
      'ApiException($statusCode${code != null ? ' $code' : ''}: $message)';
}
