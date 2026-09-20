import '../../core/api/api_client.dart';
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

  /// The whole menu in one response (`all=true`).
  Future<List<MenuItem>> fullMenu({MenuCategory? category}) async {
    final j = await _api.get(
      '/menu',
      auth: false,
      query: {'all': true, if (category != null) 'category': category.label},
    );
    return [
      for (final d in j['docs'] as List? ?? const [])
        MenuItem.fromJson(d as Map<String, dynamic>),
    ];
  }

  Future<MenuItem> item(String id) async =>
      MenuItem.fromJson(await _api.get('/menu/$id', auth: false));
}
