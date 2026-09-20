import '../../core/api/api_client.dart';
import '../models/cart.dart';

class CartRepository {
  CartRepository(this._api);

  final ApiClient _api;

  Future<Cart> get() async => Cart.fromJson(await _api.get('/cart'));

  /// Replaces the whole cart. `qty` is 1–99, at most 50 distinct items; empty [lines] empties it.
  /// Prices are never sent: the server reads them from the live menu.
  Future<Cart> replace({
    required String branchId,
    required Map<String, int> lines,
  }) async => Cart.fromJson(
    await _api.put(
      '/cart',
      body: {
        'branchId': branchId,
        'lines': [
          for (final e in lines.entries)
            if (e.value > 0) {'menuItemId': e.key, 'qty': e.value},
        ],
      },
    ),
  );

  Future<Cart> clear() async => Cart.fromJson(await _api.delete('/cart'));
}
