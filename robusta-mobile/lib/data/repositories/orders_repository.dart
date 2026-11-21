import '../../core/api/api_client.dart';
import '../models/order.dart';
import '../models/paged.dart';

class OrdersRepository {
  OrdersRepository(this._api);

  final ApiClient _api;

  /// Turns the server cart into a ticket. A guest passes [name] (required) and optionally [phone];
  /// the server ignores both for a signed-in customer. Throws [ApiException] with `CART_EMPTY`,
  /// `NAME_REQUIRED`, `CART_CHANGED` (carries `cart`), `BRANCH_CLOSED` or `BRANCH_UNAVAILABLE`,
  /// or `429` when a guest has ordered too often.
  /// [pickup] is the `pickup` field: `{mode: 'asap'}` or `{mode: 'scheduled', at}`.
  Future<Order> place({
    String? note,
    String? name,
    String? phone,
    Map<String, Object>? pickup,
  }) async {
    String? clean(String? s) {
      final t = s?.trim();
      return t == null || t.isEmpty ? null : t;
    }

    final n = clean(name), p = clean(phone), t = clean(note);
    return Order.fromJson(
      await _api.post(
        '/orders',
        body: {'name': ?n, 'phone': ?p, 'note': ?t, 'pickup': ?pickup},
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
