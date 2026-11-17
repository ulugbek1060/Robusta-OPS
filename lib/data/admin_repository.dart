import '../core/api/api_client.dart';
import 'models.dart';

/// Staff sign-in (`/staff-auth`) and the inside of the worker's branch
/// (`/admin`). The branch is never sent: the server takes it from the session
/// cookie, so this app cannot reach any other filial.
class AdminRepository {
  AdminRepository(this._api);

  final ApiClient _api;

  // ---- Session ----

  Future<StaffSession> login(String phone, String password) async =>
      StaffSession.fromJson(
        await _api.post(
          '/staff-auth/login',
          body: {'phone': phone, 'password': password},
        ),
      );

  Future<StaffSession> me() async =>
      StaffSession.fromJson(await _api.get('/staff-auth/me'));

  Future<void> logout() => _api.post('/staff-auth/logout');

  // ---- Orders ----

  /// The whole open queue and recent tickets, for the live board.
  Future<List<Order>> allOrders() async => Paged.fromJson(
    await _api.get('/admin/orders', query: {'all': 'true'}),
    Order.fromJson,
  ).docs;

  Future<Paged<Order>> orders({
    int page = 1,
    int limit = 25,
    String? q,
    OrderStatus? status,
    Channel? channel,
    int? days,
  }) async => Paged.fromJson(
    await _api.get(
      '/admin/orders',
      query: {
        'page': page,
        'limit': limit,
        'q': q?.trim(),
        'status': status?.wire,
        'channel': channel?.wire,
        'days': days,
      },
    ),
    Order.fromJson,
  );

  Future<Order> setStatus(String id, OrderStatus status) async =>
      Order.fromJson(
        await _api.patch(
          '/admin/orders/$id/status',
          body: {'status': status.wire},
        ),
      );

  /// [lines] maps `menuItemId` — or `menuItemId~sizeId` for an item sold in
  /// sizes, or `p:productId~variantId[~grind]` for a shelf product — to a
  /// quantity.
  Future<Order> createOrder({
    required Channel channel,
    required String customerName,
    required String customerPhone,
    required String note,
    required Map<String, int> lines,
  }) async => Order.fromJson(
    await _api.post(
      '/admin/orders',
      body: {
        'channel': channel.wire,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'note': note,
        'lines': [
          for (final e in lines.entries)
            if (e.value > 0)
              // A shelf product: `p:productId~variantId[~grind]` (docs/products.md).
              if (e.key.startsWith('p:'))
                {
                  'kind': 'product',
                  'productId': e.key.substring(2).split('~')[0],
                  'variantId': e.key.substring(2).split('~')[1],
                  'qty': e.value,
                  if (e.key.substring(2).split('~').length > 2)
                    'grind': e.key.substring(2).split('~')[2],
                }
              else
                {
                  'menuItemId': e.key.split('~').first,
                  'qty': e.value,
                  if (e.key.contains('~')) 'sizeId': e.key.split('~').last,
                },
        ],
      },
    ),
  );

  Stream<Json> orderEvents() => _api.orderEvents();

  // ---- Menu ----

  Future<List<MenuItem>> menu() async => Paged.fromJson(
    await _api.get('/admin/menu', query: {'all': 'true'}),
    MenuItem.fromJson,
  ).docs;

  Future<MenuItem> setAvailable(String id, bool available) async =>
      MenuItem.fromJson(
        await _api.patch('/admin/menu/$id', body: {'available': available}),
      );

  /// Switches one size (`s`, `m`, `l`) of an item on or off.
  Future<MenuItem> setSizeEnabled(
    String id,
    String sizeId,
    bool enabled,
  ) async => MenuItem.fromJson(
    await _api.patch(
      '/admin/menu/$id/sizes/$sizeId',
      body: {'enabled': enabled},
    ),
  );

  // ---- Customers ----

  Future<Paged<Customer>> customers({
    int page = 1,
    int limit = 25,
    String? q,
  }) async => Paged.fromJson(
    await _api.get(
      '/admin/customers',
      query: {'page': page, 'limit': limit, 'q': q?.trim()},
    ),
    Customer.fromJson,
  );

  Future<List<Customer>> allCustomers() async => Paged.fromJson(
    await _api.get('/admin/customers', query: {'all': 'true'}),
    Customer.fromJson,
  ).docs;

  Future<(Customer, List<Order>)> customer(String id) async {
    final j = await _api.get('/admin/customers/$id');
    return (
      Customer.fromJson(j['customer'] as Json),
      [
        for (final o in j['orders'] as List? ?? const [])
          Order.fromJson(o as Json),
      ],
    );
  }

  Future<Customer> updateCustomer(
    String id, {
    required String name,
    required String phone,
    required String email,
  }) async => Customer.fromJson(
    await _api.patch(
      '/admin/customers/$id',
      body: {'name': name, 'phone': phone, 'email': email},
    ),
  );

  Future<Customer> adjustPoints(String id, int delta) async =>
      Customer.fromJson(
        await _api.post('/admin/customers/$id/points', body: {'delta': delta}),
      );

  // ---- Analytics & store ----

  Future<AnalyticsSummary> analytics(int days) async =>
      AnalyticsSummary.fromJson(
        await _api.get('/admin/analytics/summary', query: {'days': days}),
      );

  Future<Branch> store() async =>
      Branch.fromJson(await _api.get('/admin/store'));

  Future<Branch> updateStore({
    required String name,
    required String address,
    required String phone,
    required String opensAt,
    required String closesAt,
    required bool isOpen,
  }) async => Branch.fromJson(
    await _api.put(
      '/admin/store',
      body: {
        'name': name,
        'address': address,
        'phone': phone,
        'opensAt': opensAt,
        'closesAt': closesAt,
        'isOpen': isOpen,
      },
    ),
  );

  // ---- Shelf (docs/products.md) ----

  /// The shop's products as this branch has them.
  Future<Shelf> shelf() async {
    final j = await _api.get('/admin/products');
    return Shelf(
      products: [
        for (final d in j['docs'] as List? ?? const [])
          if (d is Json) ShelfProduct.fromJson(d),
      ],
      canSeeCosts: j['canSeeCosts'] == true,
    );
  }

  /// Goods arrived, were written off (needs [note]) or were counted (an exact [qty]).
  Future<void> moveStock(
    ShelfMove kind, {
    required String productId,
    required String variantId,
    required int qty,
    String note = '',
    int? unitCost,
    String supplier = '',
    String invoiceNo = '',
  }) => _api.post(
    '/admin/stock/${kind.wire}',
    body: {
      'productId': productId,
      'variantId': variantId,
      'qty': qty,
      if (note.isNotEmpty) 'note': note,
      // A receipt's price of one unit (docs/shop-cost-and-reports.md).
      'unitCost': ?unitCost,
      if (supplier.isNotEmpty) 'supplier': supplier,
      if (invoiceNo.isNotEmpty) 'invoiceNo': invoiceNo,
    },
  );
}
