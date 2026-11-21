import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_config.dart';
import 'api_exception.dart';
import 'session_store.dart';

typedef Json = Map<String, dynamic>;

/// The staff cookie's name on the server (`STAFF_COOKIE` in middleware/session.ts).
const staffCookie = 'robusta_staff';

class ApiClient {
  ApiClient({
    required this.session,
    required this.language,
    this.onUnauthorized,
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: ApiConfig.baseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 20),
               contentType: Headers.jsonContentType,
               // Every status comes back as a response, so error bodies reach ApiException.
               validateStatus: (_) => true,
             ),
           ) {
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          // Headers stay out of the log so the session cookie is never printed.
          requestHeader: false,
          responseHeader: false,
          requestBody: true,
          responseBody: false,
          logPrint: (o) => debugPrint(o.toString()),
        ),
      );
    }
  }

  final Dio _dio;

  /// The live order stream gets a client of its own. Sharing one with the
  /// regular calls stalls them: with the stream's response held open, the next
  /// request on the same client never goes out.
  final Dio _streamDio = Dio(
    BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      validateStatus: (_) => true,
    ),
  );
  final SessionStore session;

  /// `uz`, `ru` or `en`: the server answers its `error` texts in it.
  final String Function() language;

  /// A request sent with a session came back 401: it expired or the worker
  /// was deactivated. The stored cookie is already cleared.
  final void Function()? onUnauthorized;

  /// Text shown when no response arrived; set from the app's language.
  String Function() networkMessage = () =>
      'Could not reach the server. Check your connection.';

  Future<Json> get(String path, {Map<String, Object?>? query}) =>
      _send('GET', path, query: query);

  Future<Json> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<Json> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<Json> patch(String path, {Object? body}) =>
      _send('PATCH', path, body: body);

  Future<Json> delete(String path) => _send('DELETE', path);

  /// A multipart POST of one file under [field] (the server's `image`).
  /// Dio adds the multipart boundary to the content type itself.
  Future<Json> upload(
    String path, {
    required String field,
    required String filePath,
  }) async => _send(
    'POST',
    path,
    body: FormData.fromMap({field: await MultipartFile.fromFile(filePath)}),
    contentType: Headers.multipartFormDataContentType,
  );

  Map<String, String> _headers(String? cookie) => {
    'accept-language': language(),
    if (cookie != null) 'cookie': '$staffCookie=$cookie',
  };

  Future<Json> _send(
    String method,
    String path, {
    Map<String, Object?>? query,
    Object? body,
    String? contentType,
  }) async {
    final sent = await session.read();
    final headers = _headers(sent);
    final Response<Object?> res;
    try {
      res = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query == null
            ? null
            : {
                for (final e in query.entries)
                  if (e.value != null && e.value != '') e.key: e.value,
              },
        options: Options(
          method: method,
          headers: headers,
          contentType: contentType,
        ),
      );
    } on DioException {
      throw ApiException(message: networkMessage(), code: ApiCode.network);
    }

    _captureCookie(res.headers);

    final status = res.statusCode ?? 0;
    if (status >= 200 && status < 300) {
      final data = res.data;
      return data is Json ? data : <String, dynamic>{};
    }
    // Only for the cookie this request carried: a sign-in that finished
    // meanwhile has replaced it, and that one is still good.
    if (status == 401 && sent != null && await session.read() == sent) {
      await session.clear();
      onUnauthorized?.call();
    }
    throw ApiException.fromResponse(status, res.data);
  }

  /// Keeps the session cookie the server sets on sign-in, and forgets it when
  /// the server clears it on logout.
  void _captureCookie(Headers headers) {
    for (final raw in headers['set-cookie'] ?? const <String>[]) {
      final pair = raw.split(';').first;
      final eq = pair.indexOf('=');
      if (eq < 0 || pair.substring(0, eq).trim() != staffCookie) continue;
      final value = pair.substring(eq + 1).trim();
      final expired = raw.toLowerCase().contains('expires=thu, 01 jan 1970');
      if (value.isEmpty || expired) {
        unawaited(session.clear());
      } else {
        unawaited(session.write(value));
      }
    }
  }

  /// The branch's live order feed (`GET /admin/orders/stream`): server-sent
  /// events, one full ticket per `order` event. The stream ends (done or
  /// error) when the connection drops; the caller reconnects. Cancelling the
  /// subscription aborts the request rather than waiting on it.
  Stream<Json> orderEvents() {
    final abort = CancelToken();
    StreamSubscription<String>? lines;
    late final StreamController<Json> out;

    Future<void> open() async {
      final sent = await session.read();
      final Response<ResponseBody> res;
      try {
        res = await _streamDio.get<ResponseBody>(
          '/admin/orders/stream',
          cancelToken: abort,
          options: Options(
            headers: {..._headers(sent), 'accept': 'text/event-stream'},
            responseType: ResponseType.stream,
            // The server sends a comment every 25 s, so a longer silence
            // means the connection is dead.
            receiveTimeout: const Duration(seconds: 70),
          ),
        );
      } on DioException {
        if (!abort.isCancelled) {
          out.addError(
            ApiException(message: networkMessage(), code: ApiCode.network),
          );
          await out.close();
        }
        return;
      }
      final status = res.statusCode ?? 0;
      if (status != 200 || res.data == null) {
        if (status == 401 && sent != null && await session.read() == sent) {
          await session.clear();
          onUnauthorized?.call();
        }
        out.addError(
          ApiException(message: 'Stream failed ($status)', statusCode: status),
        );
        await out.close();
        return;
      }

      var event = '';
      final data = StringBuffer();
      lines = res.data!.stream
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
              if (line.isEmpty) {
                if (event == 'order' && data.isNotEmpty) {
                  final decoded = jsonDecode(data.toString());
                  if (decoded is Json) out.add(decoded);
                }
                event = '';
                data.clear();
              } else if (line.startsWith('event:')) {
                event = line.substring(6).trim();
              } else if (line.startsWith('data:')) {
                if (data.isNotEmpty) data.write('\n');
                data.write(line.substring(5).trimLeft());
              }
              // Comment lines (": ping") and `retry:` need nothing.
            },
            onError: (Object e) {
              if (!abort.isCancelled) out.addError(e);
              out.close();
            },
            onDone: out.close,
            cancelOnError: true,
          );
    }

    out = StreamController<Json>(
      onListen: () => unawaited(open()),
      // Not awaited: cancelling must not wait for a body that never ends.
      onCancel: () {
        abort.cancel();
        unawaited(lines?.cancel());
      },
    );
    return out.stream;
  }
}
