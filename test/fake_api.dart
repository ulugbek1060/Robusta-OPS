import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:robustamobile/core/api/api_client.dart';
import 'package:robustamobile/core/api/token_storage.dart';

const fakeMenu = [
  {
    'id': 'flat-white',
    'name': 'Flat White',
    'category': 'Coffee',
    'price': 4.75,
    'description': 'Ristretto and silky whole milk.',
    'roast': 'Medium',
    'origin': 'Ethiopia',
    'caffeineMg': 130,
    'calories': 120,
    'prepMinutes': 4,
    'ingredients': [
      {'name': 'Espresso', 'amount': '2 shots'},
      {'name': 'Whole milk', 'amount': '180 ml'},
    ],
    'imageUrl': '',
  },
  {
    'id': 'honey-oat',
    'name': 'Honey Oat Latte',
    'category': 'Coffee',
    'price': 5.5,
    'description':
        'Wildflower honey stirred into the shot while it is still warm, then oat milk over ice.',
    'roast': 'Light',
    'origin': 'Wildflower honey',
    'caffeineMg': 95,
    'calories': 180,
    'prepMinutes': 5,
    'ingredients': [
      {'name': 'Espresso', 'amount': '1 shot'},
      {'name': 'Oat milk', 'amount': '200 ml'},
    ],
    'imageUrl': '',
  },
  {
    'id': 'nitro',
    'name': 'Nitro Cold Brew',
    'category': 'Coffee',
    'price': 5.25,
    'description': '18h steep, nitrogen infused.',
    'origin': '18h steep',
    'imageUrl': '',
  },
  {
    'id': 'matcha',
    'name': 'Matcha Cloud',
    'category': 'Tea',
    'price': 5.75,
    'description': 'Ceremonial matcha, cold foam.',
    'origin': 'Ceremonial',
    'imageUrl': '',
  },
  {
    'id': 'sencha',
    'name': 'Sencha',
    'category': 'Tea',
    'price': 3.5,
    'description': 'Green tea.',
    'imageUrl': '',
  },
  {
    'id': 'bun',
    'name': 'Cardamom Bun',
    'category': 'Pastry',
    'price': 3.9,
    'description': 'Baked at 5am.',
    'origin': 'Baked at 5am',
    'imageUrl': '',
  },
];

/// Serves just enough of docs/mobile-api.md for the UI to run without a server.
class FakeApi implements HttpClientAdapter {
  final requests = <String>[];
  Map<String, int> cartLines = {};
  Map<String, dynamic>? order;

  Map<String, dynamic> _cart() {
    final lines = [
      for (final e in cartLines.entries)
        () {
          final m = fakeMenu.firstWhere((m) => m['id'] == e.key);
          final price = (m['price'] as num).toDouble();
          return {
            'menuItemId': e.key,
            'name': m['name'],
            'price': price,
            'qty': e.value,
            'lineTotal': price * e.value,
            'imageUrl': '',
          };
        }(),
    ];
    return {
      'branchId': cartLines.isEmpty ? null : 'old-town',
      'lines': lines,
      'total': lines.fold<double>(0, (s, l) => s + (l['lineTotal'] as double)),
      'removed': [],
    };
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    requests.add('${o.method} ${o.path}');
    Object? out;
    var status = 200;
    switch ('${o.method} ${o.path}') {
      case 'GET /me':
        out = {
          'id': '1',
          'phone': '998917778899',
          'fullName': 'Mira Okonkwo',
          'birthDate': null,
          'gender': null,
          'email': null,
          'preferredBranchId': null,
          'profileComplete': true,
          'createdAt': '2024-03-01T00:00:00Z',
        };
      case 'GET /branches':
        out = {
          'docs': [
            {
              'id': 'old-town',
              'name': 'Old Town',
              'address': 'Mill Lane 1',
              'phone': '',
              'lat': 41.3,
              'lng': 69.2,
              'opensAt': '08:00',
              'closesAt': '22:00',
              'isOpen': true,
            },
          ],
        };
      case 'GET /menu':
        out = {'docs': fakeMenu};
      case 'GET /cart':
        out = _cart();
      case 'PUT /cart':
        final data = o.data as Map;
        cartLines = {
          for (final l in data['lines'] as List)
            l['menuItemId'] as String: l['qty'] as int,
        };
        out = _cart();
      case 'GET /orders':
        out = {
          'docs': [?order],
          'page': 1,
          'limit': 50,
          'totalDocs': order == null ? 0 : 1,
          'totalPages': 1,
          'hasNextPage': false,
        };
      case 'POST /orders':
        final cart = _cart();
        order = {
          'id': '1271',
          'branchId': 'old-town',
          'branchName': 'Old Town',
          'status': 'new',
          'lines': cart['lines'],
          'total': cart['total'],
          'note': (o.data as Map)['note'],
          'placedAt': '2026-09-20T09:41:00Z',
          'readyAt': null,
          'completedAt': null,
        };
        cartLines = {};
        status = 201;
        out = order;
      case 'GET /orders/1271':
        out = order;
      default:
        return ResponseBody.fromString(
          jsonEncode({'error': 'not found'}),
          404,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
    }
    return ResponseBody.fromString(
      jsonEncode(out),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient fakeClient(FakeApi api, TokenStorage tokens) => ApiClient(
  tokens: tokens,
  dio: Dio(
    BaseOptions(baseUrl: 'http://x/api/app', validateStatus: (_) => true),
  )..httpClientAdapter = api,
);
