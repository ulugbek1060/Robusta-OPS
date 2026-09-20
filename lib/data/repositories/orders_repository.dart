import '../../core/api/api_client.dart';
import '../models/order.dart';
import '../models/paged.dart';

class OrdersRepository {
  OrdersRepository(this._api);

  final ApiClient _api;

  /// Turns the server cart into a ticket. Throws [ApiException] with `CART_EMPTY`,
  /// `CART_CHANGED` (carries `cart`), `BRANCH_CLOSED` or `BRANCH_UNAVAILABLE`.
  Future<Order> place({String? note}) async {
    final trimmed = note?.trim();
    return Order.fromJson(
      await _api.post(
        '/orders',
        body: {if (trimmed != null && trimmed.isNotEmpty) 'note': trimmed},
      ),
    );
  }

  Future<Paged<Order>> list({
    OrderStatus? status,
    int page = 1,
    int limit = 25,
  }) async => Paged.fromJson(
    await _api.get(
      '/orders',
      query: {
        if (status != null) 'status': status.wire,
        'page': page,
        'limit': limit,
      },
    ),
    Order.fromJson,
  );

  Future<Order> get(String id) async =>
      Order.fromJson(await _api.get('/orders/$id'));
}
