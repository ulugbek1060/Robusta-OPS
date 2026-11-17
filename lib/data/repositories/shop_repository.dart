import '../../core/api/api_client.dart';
import '../models/product.dart';

/// The shop's shelf goods (docs/products.md). Open without an account, like the menu.
class ShopRepository {
  ShopRepository(this._api);

  final ApiClient _api;

  /// Every product on sale. With [branchId], each variant says whether that
  /// branch has it, at its price, and what it has comes first.
  Future<List<ShopProduct>> products({String? branchId}) async {
    final j = await _api.get(
      '/shop/products',
      auth: false,
      query: {'all': true, 'branchId': ?branchId},
    );
    return [
      for (final d in j['docs'] as List? ?? const [])
        if (d is Map<String, dynamic>) ShopProduct.fromJson(d),
    ];
  }

  Future<ShopProduct> product(String id, {String? branchId}) async =>
      ShopProduct.fromJson(
        await _api.get(
          '/shop/products/$id',
          auth: false,
          query: {'branchId': ?branchId},
        ),
      );

  /// The branches that have [id] on the shelf right now.
  Future<List<ProductAtBranch>> branchesWith(String id) async {
    final j = await _api.get('/shop/products/$id/branches', auth: false);
    return [
      for (final d in j['docs'] as List? ?? const [])
        if (d is Map<String, dynamic>) ProductAtBranch.fromJson(d),
    ];
  }
}
