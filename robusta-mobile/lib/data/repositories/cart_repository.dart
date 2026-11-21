import '../../core/api/api_client.dart';
import '../models/cart.dart';
import '../models/line_choice.dart';

class CartRepository {
  CartRepository(this._api);

  final ApiClient _api;

  Future<Cart> get() async => Cart.fromJson(await _api.get('/cart'));

  /// Replaces the cart's items; the branch already chosen (if any) is left as it is.
  /// `qty` is 1–99, at most 50 lines; an empty [lines] empties the cart **and clears its branch**.
  /// Prices are never sent: the server reads them from the live menu.
  ///
  /// The same drink can be on several lines, one per size. Each line also
  /// carries the options and note kept for it in [choices] (by line key), as
  /// docs/mobile-item-options.md specifies; a server without them ignores them.
  Future<Cart> replace({
    required List<CartDraft> lines,
    Map<String, LineChoice> choices = const {},
  }) async => Cart.fromJson(
    await _api.put(
      '/cart',
      body: {
        'lines': [
          for (final l in lines)
            if (l.qty > 0)
              l.isProduct
                  // A shelf product carries no drink options (docs/products.md).
                  ? l.toJson()
                  : {
                      'menuItemId': l.menuItemId,
                      'qty': l.qty,
                      // The line's own size wins over whatever the choice remembers.
                      ...?(choices[l.key]?.toJson()?..remove('sizeId')),
                      'sizeId': ?l.sizeId,
                    },
        ],
      },
    ),
  );

  /// Chooses or changes the cart's branch without touching its items. The cart must already
  /// have items (`CART_EMPTY` otherwise), and the branch must exist (`BRANCH_NOT_FOUND`).
  /// A closed branch can be chosen: the returned `branch.isOpen` says so.
  Future<Cart> setBranch(String branchId) async => Cart.fromJson(
    await _api.put('/cart/branch', body: {'branchId': branchId}),
  );

  Future<Cart> clear() async => Cart.fromJson(await _api.delete('/cart'));
}
