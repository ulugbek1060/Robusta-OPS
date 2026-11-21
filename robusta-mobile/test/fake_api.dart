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
    'price': 25000,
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
    'price': 32000,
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
    'price': 30000,
    'description': '18h steep, nitrogen infused.',
    'origin': '18h steep',
    'imageUrl': '',
  },
  {
    'id': 'matcha',
    'name': 'Matcha Cloud',
    'category': 'Tea',
    'price': 34000,
    'description': 'Ceremonial matcha, cold foam.',
    'origin': 'Ceremonial',
    'imageUrl': '',
  },
  {
    'id': 'sencha',
    'name': 'Sencha',
    'category': 'Tea',
    'price': 18000,
    'description': 'Green tea.',
    'imageUrl': '',
    // Sold in sizes; M is the default (docs/mobile-item-options.md).
    'sizes': [
      {'id': 's', 'label': 'S', 'volumeMl': 250, 'price': 15000},
      {
        'id': 'm',
        'label': 'M',
        'volumeMl': 350,
        'price': 18000,
        'default': true,
      },
      {'id': 'l', 'label': 'L', 'volumeMl': 450, 'price': 22000},
    ],
  },
  {
    'id': 'bun',
    'name': 'Cardamom Bun',
    'category': 'Pastry',
    'price': 22000,
    'description': 'Baked at 5am.',
    'origin': 'Baked at 5am',
    'imageUrl': '',
  },
];

/// Serves just enough of docs/mobile-api.md for the UI to run without a server.
class FakeApi implements HttpClientAdapter {
  final requests = <String>[];

  /// Body of the last `POST /orders`.
  Map? orderBody;

  /// The device the server has an FCM token for, as `PUT /push/token` left it.
  /// `null` before the first call and after `DELETE /push/token`.
  Map? pushDevice;

  /// `Accept-Language` of the latest request, `null` when it had none.
  String? language;
  Map<String, int> cartLines = {};

  /// The last `PUT /cart` body's lines, as sent (with any size/options/note).
  List<Map> cartBody = [];
  String? cartBranchId;
  Map<String, dynamic>? order;

  /// When true, every request fails as if the phone had no network.
  bool offline = false;

  /// What `GET /banners` answers with (docs/banners.md). Empty by default.
  List<Map<String, dynamic>> banners = [];

  /// When true, `GET /banners` fails with a server error.
  bool bannersFail = false;

  /// `?branchId=` of the latest `GET /banners`, `null` when it had none.
  String? bannersBranchId;

  /// The cart as it was when the last order was placed: what the server puts
  /// back when the café declines the order or lets it time out.
  Map<String, int> _placedLines = {};
  String? _placedBranchId;

  /// Off by default, so the one branch is picked by itself as on a
  /// one-shop chain. When on, `river` is listed too, with its own menu.
  bool twoBranches = false;

  /// What Riverside does differently from the chain menu: its own unit
  /// prices by line key, and items it does not sell at all.
  static const riverPrices = {'flat-white': 27000.0, 'sencha~s': 16000.0};
  static const riverUnlisted = {'bun'};

  static const river = {
    'id': 'river',
    'name': 'Riverside',
    'address': 'Embankment 3',
    'phone': '',
    'lat': 41.31,
    'lng': 69.25,
    'opensAt': '07:00',
    'closesAt': '23:00',
    'isOpen': true,
    'logoUrl': '',
    'coverUrl': '',
    'bio': 'Tables on the water, and the city’s slowest sunsets.',
  };

  Map<String, Object?>? _branchById(Object? id) => id == _branch['id']
      ? _branch
      : (twoBranches && id == river['id'] ? river : null);

  /// [menu] as [branchId] sells it.
  static List<Map<String, Object?>> menuAt(String? branchId) => [
    for (final m in fakeMenu)
      if (branchId != 'river' || !riverUnlisted.contains(m['id']))
        branchId != 'river'
            ? m
            : {
                ...m,
                'price': riverPrices[m['id']] ?? m['price'],
                if (m['sizes'] != null)
                  'sizes': [
                    for (final x in (m['sizes'] as List).cast<Map>())
                      {
                        ...x,
                        'price':
                            riverPrices['${m['id']}~${x['id']}'] ?? x['price'],
                      },
                  ],
              },
  ];

  static const _branch = {
    'id': 'old-town',
    'name': 'Old Town',
    'address': 'Mill Lane 1',
    'phone': '',
    'lat': 41.3,
    'lng': 69.2,
    'opensAt': '08:00',
    'closesAt': '22:00',
    'isOpen': true,
  };

  /// Mirrors the dev server: `POST /auth/otp/request` echoes this back as `devCode`,
  /// and `POST /auth/otp/verify` accepts only this code.
  String otpCode = '163549';

  /// When true, `POST /auth/otp/verify` returns a brand-new account with no name or birth
  /// date yet (`profileComplete: false`), as docs/mobile-profile-changes.md describes for a
  /// first-time sign-up; `PUT /me/profile` then fills [_newProfile] in.
  bool freshSignUp = false;

  final _newProfile = {
    'id': '2',
    'phone': '998905550011',
    'fullName': '',
    'birthDate': null,
    'profileComplete': false,
    'createdAt': '2026-09-23T00:00:00Z',
  };

  static const _profile = {
    'id': '1',
    'phone': '998917778899',
    'fullName': 'Mira Okonkwo',
    'birthDate': '1998-05-14',
    'profileComplete': true,
    'createdAt': '2024-03-01T00:00:00Z',
  };

  /// Puts ticket #1271 in the store, as if it had been placed before this run —
  /// `GET /orders` and `GET /orders/1271` then serve it without a checkout.
  void seedOrder({
    String status = 'new',
    DateTime? acceptBy,
    String? cancelReason,
  }) {
    final item = fakeMenu.first;
    final price = (item['price'] as num).toDouble();
    order = {
      'id': '1271',
      'branchId': _branch['id'],
      'branchName': _branch['name'],
      'status': status,
      'lines': [
        {
          'menuItemId': item['id'],
          'name': item['name'],
          'price': price,
          'qty': 1,
          'lineTotal': price,
          'imageUrl': '',
        },
      ],
      'total': price,
      'note': null,
      'placedAt': '2026-09-20T09:41:00Z',
      'readyAt': null,
      'completedAt': null,
      'acceptBy': acceptBy?.toUtc().toIso8601String(),
      'acceptedAt': null,
      'cancelReason': cancelReason,
    };
  }

  /// Staff pressed "Accept order".
  void accept() => order!
    ..['status'] = 'new'
    ..['acceptBy'] = null
    ..['acceptedAt'] = DateTime.now().toUtc().toIso8601String();

  /// Staff pressed "Cancel order" (`declined`), or nobody answered (`timeout`).
  /// Like the server, puts the order's items back in the cart.
  void notAccept(String reason) {
    order!
      ..['status'] = 'cancelled'
      ..['acceptBy'] = null
      ..['cancelReason'] = reason;
    cartLines = {..._placedLines};
    cartBranchId = _placedBranchId;
  }

  Map<String, dynamic> _cart() {
    // Priced as the cart's branch sells each item; what it does not sell is set aside.
    final menu = menuAt(cartBranchId);
    final removed = [
      for (final e in cartLines.entries)
        if (!menu.any((m) => m['id'] == e.key.split('~').first))
          {
            'menuItemId': e.key.split('~').first,
            'name': fakeMenu.firstWhere(
              (m) => m['id'] == e.key.split('~').first,
            )['name'],
            'reason': 'not_at_branch',
          },
    ];
    final lines = [
      for (final e in cartLines.entries)
        if (menu.any((m) => m['id'] == e.key.split('~').first))
          () {
            // Keys are `menuItemId`, or `menuItemId~sizeId` like the server's lineId.
            final [id, ...rest] = e.key.split('~');
            final m = menu.firstWhere((m) => m['id'] == id);
            final size = rest.isEmpty
                ? null
                : (m['sizes'] as List).cast<Map>().firstWhere(
                    (x) => x['id'] == rest.first,
                  );
            final price = ((size ?? m)['price'] as num).toDouble();
            return {
              'menuItemId': id,
              if (size != null) ...{
                'lineId': e.key,
                'sizeId': size['id'],
                'size': {'id': size['id'], 'label': size['label']},
              },
              'name': m['name'],
              'price': price,
              'qty': e.value,
              'lineTotal': price * e.value,
              'imageUrl': '',
            };
          }(),
    ];
    return {
      'branchId': cartBranchId,
      'branch': _branchById(cartBranchId),
      'lines': lines,
      'total': lines.fold<double>(
        0,
        (s, l) => s + ((l['lineTotal'] as num).toDouble()),
      ),
      'removed': removed,
    };
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) async {
    requests.add('${o.method} ${o.path}');
    language = o.headers['accept-language'] as String?;
    if (offline) {
      throw DioException.connectionError(requestOptions: o, reason: 'offline');
    }
    Object? out;
    var status = 200;
    final guest = o.headers['authorization'] == 'Bearer guest-tok';
    switch ('${o.method} ${o.path}') {
      case 'POST /auth/guest':
        status = 201;
        out = {
          'token': 'guest-tok',
          'tokenType': 'Bearer',
          'expiresIn': 2592000,
          'kind': 'guest',
          'guestId': 'g-1',
        };
      case 'GET /session' when o.headers['authorization'] == 'Bearer expired':
        status = 401;
        out = {'error': 'Token expired'};
      case 'GET /session':
        out = guest
            ? {'kind': 'guest'}
            : {'kind': 'customer', 'profile': _profile};
      case 'GET /me':
        out = _profile;
      case 'GET /banners':
        bannersBranchId = o.queryParameters['branchId'] as String?;
        if (bannersFail) {
          status = 500;
          out = {'error': 'Something went wrong'};
          break;
        }
        out = {'docs': banners};
      case 'POST /auth/otp/request':
        out = {
          'ok': true,
          'expiresInSeconds': 120,
          'resendAfterSeconds': 60,
          'devCode': otpCode,
        };
      case 'POST /auth/otp/verify':
        final data = o.data as Map;
        if (data['code'] != otpCode) {
          status = 400;
          out = {
            'error': 'Incorrect code',
            'code': 'OTP_INCORRECT',
            'attemptsLeft': 4,
          };
          break;
        }
        final profile = freshSignUp ? _newProfile : _profile;
        out = {
          'token': 'tok',
          'tokenType': 'Bearer',
          'expiresIn': 2592000,
          'isNewUser': freshSignUp,
          'profileComplete': profile['profileComplete'],
          'profile': profile,
        };
      case 'PUT /me/profile':
        final data = o.data as Map;
        _newProfile['fullName'] = data['fullName'];
        _newProfile['birthDate'] = data['birthDate'];
        _newProfile['profileComplete'] =
            (data['fullName'] as String?)?.trim().isNotEmpty == true &&
            data['birthDate'] != null;
        out = _newProfile;
      case 'GET /branches':
        out = {
          'docs': [_branch, if (twoBranches) river],
        };
      case 'GET /branches/river' when twoBranches:
        out = river;
      // The first two drinks have sold; the rest are the system's picks.
      case 'GET /menu/top':
        final menu = menuAt(o.queryParameters['branchId'] as String?);
        out = {
          'docs': [
            for (final (i, m) in menu.indexed)
              {...m, 'topSeller': i < 2, 'sold': i < 2 ? 10 - i : 0},
          ],
        };
      case 'GET /menu':
        out = {'docs': menuAt(o.queryParameters['branchId'] as String?)};
      case 'GET /cart':
        out = _cart();
      case 'PUT /cart':
        final data = o.data as Map;
        cartBody = [for (final l in data['lines'] as List) l as Map];
        cartLines = {};
        for (final l in data['lines'] as List) {
          final key = l['sizeId'] == null
              ? l['menuItemId'] as String
              : '${l['menuItemId']}~${l['sizeId']}';
          cartLines[key] = (cartLines[key] ?? 0) + (l['qty'] as int);
        }
        // An empty cart has no branch either; an old-style call may still send one.
        if (cartLines.isEmpty) {
          cartBranchId = null;
        } else if (data['branchId'] is String) {
          cartBranchId = data['branchId'] as String;
        }
        out = _cart();
      case 'PUT /cart/branch':
        if (cartLines.isEmpty) {
          status = 400;
          out = {'error': 'Your cart is empty.', 'code': 'CART_EMPTY'};
          break;
        }
        final branchId = (o.data as Map)['branchId'];
        if (_branchById(branchId) == null) {
          status = 400;
          out = {
            'error': 'Choose a branch that exists.',
            'code': 'BRANCH_NOT_FOUND',
          };
          break;
        }
        cartBranchId = branchId as String;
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
        if (cartBranchId == null) {
          status = 400;
          out = {
            'error': 'Choose the branch that should prepare your order.',
            'code': 'BRANCH_REQUIRED',
          };
          break;
        }
        orderBody = o.data as Map;
        final name = orderBody!['name'];
        if (guest && (name is! String || name.trim().length < 2)) {
          status = 400;
          out = {'error': 'Name required', 'code': 'NAME_REQUIRED'};
          break;
        }
        final cart = _cart();
        order = {
          'id': '1271',
          'branchId': cartBranchId,
          'branchName': _branch['name'],
          'status': 'pending',
          'lines': cart['lines'],
          'total': cart['total'],
          'note': orderBody!['note'],
          'placedAt': '2026-09-20T09:41:00Z',
          'readyAt': null,
          'completedAt': null,
          'acceptBy': DateTime.now()
              .add(const Duration(minutes: 2))
              .toUtc()
              .toIso8601String(),
          'acceptedAt': null,
          'cancelReason': null,
        };
        _placedLines = cartLines;
        _placedBranchId = cartBranchId;
        cartLines = {};
        cartBranchId = null;
        status = 201;
        out = order;
      case 'GET /orders/1271':
        out = order;
      case 'PUT /push/token':
        // The same validation the server does, so a malformed device id or
        // platform fails the test instead of passing quietly.
        final data = o.data as Map;
        final deviceId = data['deviceId'];
        final token = data['token'];
        if (deviceId is! String ||
            !RegExp(r'^[A-Za-z0-9._:-]{8,200}$').hasMatch(deviceId) ||
            token is! String ||
            token.isEmpty ||
            !['android', 'ios'].contains(data['platform'])) {
          status = 400;
          out = {'error': 'Send deviceId, token and platform.'};
          break;
        }
        if (data.containsKey('lang') &&
            !['uz', 'ru', 'en'].contains(data['lang'])) {
          status = 400;
          out = {'error': 'lang must be "uz", "ru" or "en".'};
          break;
        }
        pushDevice = data;
        out = {'ok': true};
      case 'DELETE /push/token':
        if ((o.data as Map?)?['deviceId'] != pushDevice?['deviceId']) {
          status = 400;
          out = {'error': 'Send the deviceId.'};
          break;
        }
        pushDevice = null;
        out = {'ok': true};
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

ApiClient fakeClient(
  FakeApi api,
  TokenStorage tokens, {
  String Function()? language,
}) => ApiClient(
  tokens: tokens,
  language: language,
  dio: Dio(
    BaseOptions(baseUrl: 'http://x/api/app', validateStatus: (_) => true),
  )..httpClientAdapter = api,
);
