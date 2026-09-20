import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:robustamobile/core/api/api_client.dart';
import 'package:robustamobile/core/api/api_exception.dart';
import 'package:robustamobile/core/api/token_storage.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.status, this.body, {this.headers = const {}});

  final int status;
  final Object? body;
  final Map<String, List<String>> headers;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_FakeAdapter a, TokenStorage t, {void Function()? on401}) =>
    ApiClient(
      tokens: t,
      onUnauthorized: on401,
      dio: Dio(
        BaseOptions(baseUrl: 'http://x/api/app', validateStatus: (_) => true),
      )..httpClientAdapter = a,
    );

void main() {
  test('sends the bearer token, but not when auth is false', () async {
    final tokens = MemoryTokenStorage()..write('abc');
    final adapter = _FakeAdapter(200, {'ok': true});
    final api = _client(adapter, tokens);

    await api.get('/me');
    expect(adapter.last!.headers['authorization'], 'Bearer abc');

    await api.post('/auth/otp/request', auth: false);
    expect(adapter.last!.headers.containsKey('authorization'), isFalse);
  });

  test('401 with a token clears it and signals sign-out', () async {
    final tokens = MemoryTokenStorage()..write('old');
    var signalled = false;
    final api = _client(
      _FakeAdapter(401, {'error': 'expired'}),
      tokens,
      on401: () => signalled = true,
    );

    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    expect(await tokens.read(), isNull);
    expect(signalled, isTrue);
  });

  test('401 without a token does not signal sign-out', () async {
    var signalled = false;
    final api = _client(
      _FakeAdapter(401, {'error': 'nope'}),
      MemoryTokenStorage(),
      on401: () => signalled = true,
    );
    await expectLater(api.get('/me'), throwsA(isA<ApiException>()));
    expect(signalled, isFalse);
  });

  test('OTP_INCORRECT exposes attemptsLeft', () async {
    final api = _client(
      _FakeAdapter(400, {
        'error': 'Wrong code',
        'code': 'OTP_INCORRECT',
        'attemptsLeft': 3,
      }),
      MemoryTokenStorage(),
    );
    final e = await api
        .post('/auth/otp/verify', auth: false)
        .then<ApiException?>((_) => null)
        .catchError((e) => e as ApiException);
    expect(e!.code, ApiCode.otpIncorrect);
    expect(e.attemptsLeft, 3);
  });

  test(
    '429 reads retryAfterSec, falling back to the Retry-After header',
    () async {
      final fromBody = _client(
        _FakeAdapter(429, {'error': 'slow down', 'retryAfterSec': 42}),
        MemoryTokenStorage(),
      );
      final fromHeader = _client(
        _FakeAdapter(
          429,
          {'error': 'slow down'},
          headers: {
            'retry-after': ['30'],
          },
        ),
        MemoryTokenStorage(),
      );
      ApiException? a, b;
      try {
        await fromBody.get('/x');
      } on ApiException catch (e) {
        a = e;
      }
      try {
        await fromHeader.get('/x');
      } on ApiException catch (e) {
        b = e;
      }
      expect(a!.retryAfterSec, 42);
      expect(b!.retryAfterSec, 30);
      expect(a.isRateLimited, isTrue);
    },
  );

  test('CART_CHANGED carries the current cart', () async {
    final api = _client(
      _FakeAdapter(409, {
        'error': 'Cart changed',
        'code': 'CART_CHANGED',
        'cart': {
          'branchId': 'old-town',
          'lines': [],
          'total': 0,
          'removed': [
            {
              'menuItemId': 'cold-brew',
              'name': 'Cold Brew',
              'reason': 'unavailable',
            },
          ],
        },
      }),
      MemoryTokenStorage(),
    );
    ApiException? e;
    try {
      await api.post('/orders');
    } on ApiException catch (x) {
      e = x;
    }
    expect(e!.code, ApiCode.cartChanged);
    expect(e.cart!.removed.single.name, 'Cold Brew');
  });
}
