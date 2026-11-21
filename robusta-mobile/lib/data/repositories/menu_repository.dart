import '../../core/api/api_client.dart';
import '../models/banner.dart';
import '../models/menu.dart';
import '../models/paged.dart';

class MenuRepository {
  MenuRepository(this._api);

  final ApiClient _api;

  Future<List<Branch>> branches() async {
    final j = await _api.get('/branches', auth: false);
    return [
      for (final b in j['docs'] as List? ?? const [])
        Branch.fromJson(b as Map<String, dynamic>),
    ];
  }

  /// The live home-screen banners for [branchId] (or the every-branch ones
  /// before a branch is chosen), in order, in the `Accept-Language` language.
  Future<List<HomeBanner>> banners({String? branchId}) async {
    final j = await _api.get(
      '/banners',
      auth: false,
      query: {'branchId': ?branchId},
    );
    return [
      for (final d in j['docs'] as List? ?? const [])
        if (d is Map<String, dynamic>) HomeBanner.fromJson(d),
    ].where((b) => b.image.isNotEmpty).toList();
  }

  /// One branch with its profile (logo, background photo, bio).
  Future<Branch> branch(String id) async =>
      Branch.fromJson(await _api.get('/branches/$id', auth: false));

  Future<Paged<MenuItem>> menu({
    MenuCategory? category,
    String? search,
    int page = 1,
    int limit = 25,
  }) async => Paged.fromJson(
    await _api.get(
      '/menu',
      auth: false,
      query: {
        if (category != null) 'category': category.label,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'limit': limit,
      },
    ),
    MenuItem.fromJson,
  );

  /// The whole menu in one response (`all=true`). With [branchId], only what
  /// that branch sells, at its own prices; without, the chain's menu and prices.
  Future<List<MenuItem>> fullMenu({
    MenuCategory? category,
    String? branchId,
  }) async {
    final j = await _api.get(
      '/menu',
      auth: false,
      query: {
        'all': true,
        if (category != null) 'category': category.label,
        'branchId': ?branchId,
      },
    );
    return [
      for (final d in j['docs'] as List? ?? const [])
        MenuItem.fromJson(d as Map<String, dynamic>),
    ];
  }

  /// The best sellers of the last 30 days (at [branchId], or chain-wide), at
  /// its prices. While too little has sold the server tops them up with its
  /// own random picks of the day, which come with `topSeller: false`.
  Future<List<TopSeller>> topSellers({String? branchId, int limit = 8}) async {
    final j = await _api.get(
      '/menu/top',
      auth: false,
      query: {'limit': limit, 'branchId': ?branchId},
    );
    return [
      for (final d in j['docs'] as List? ?? const [])
        if (d is Map<String, dynamic>)
          TopSeller(
            item: MenuItem.fromJson(d),
            top: d['topSeller'] as bool? ?? false,
            sold: (d['sold'] as num?)?.toInt() ?? 0,
          ),
    ];
  }

  Future<MenuItem> item(String id, {String? branchId}) async =>
      MenuItem.fromJson(
        await _api.get(
          '/menu/$id',
          auth: false,
          query: {'branchId': ?branchId},
        ),
      );
}
