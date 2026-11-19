import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models.dart';
import 'providers.dart';
import 'session.dart';

class BoardState {
  const BoardState({
    this.orders = const [],
    this.loading = true,
    this.error,
    this.live = false,
  });

  /// The live slice of this branch's tickets — every open one plus today's —
  /// kept current by the order stream. History pages from the server itself.
  final List<Order> orders;
  final bool loading;

  /// Set when the first load failed; the board shows a retry.
  final Object? error;

  /// Whether the live stream is connected. While it is not, the board says
  /// it is reconnecting (and tickets may be stale).
  final bool live;

  BoardState copyWith({
    List<Order>? orders,
    bool? loading,
    Object? error,
    bool clearError = false,
    bool? live,
  }) => BoardState(
    orders: orders ?? this.orders,
    loading: loading ?? this.loading,
    error: clearError ? null : (error ?? this.error),
    live: live ?? this.live,
  );

  /// New tickets in the order they are due (a scheduled one waits its turn);
  /// the rest in the order they came.
  List<Order> withStatus(OrderStatus s) =>
      orders.where((o) => o.status == s).toList()..sort(
        (a, b) => s == OrderStatus.newOrder
            ? a.dueAt.compareTo(b.dueAt)
            : a.placedAt.compareTo(b.placedAt),
      );
}

/// The branch's ticket queue: the web panel's AdminContext, for a phone.
///
/// Loads the open and today's tickets once, then follows `GET /admin/orders/stream` (one
/// event per ticket placed or changed anywhere: the mobile app, another
/// till, the owner's view). After a dropped connection the whole list is
/// fetched again, since events sent while it was down are gone.
class BoardController extends Notifier<BoardState> {
  StreamSubscription<Json>? _sub;
  Timer? _retry;
  int _attempt = 0;
  bool _disposed = false;

  /// Counter orders this phone is placing: the stream may deliver one before
  /// the POST returns, and the barista who rang it up needs no chime.
  int _creating = 0;

  @override
  BoardState build() {
    // One board per signed-in worker; a sign-out disposes it.
    ref.watch(sessionProvider.select((s) => s.staff?.workerId));
    ref.onDispose(() {
      _disposed = true;
      _retry?.cancel();
      _sub?.cancel();
    });
    _disposed = false;
    Future.microtask(() async {
      await refresh();
      _connect();
    });
    return const BoardState();
  }

  Future<void> refresh() async {
    try {
      final now = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day);
      final orders = await ref.read(repoProvider).liveOrders(midnight);
      if (_disposed) return;
      state = state.copyWith(orders: orders, loading: false, clearError: true);
    } catch (e) {
      if (_disposed) return;
      // A failed refresh keeps the tickets already on screen.
      state = state.copyWith(
        loading: false,
        error: state.orders.isEmpty ? e : null,
      );
      if (state.orders.isNotEmpty) rethrow;
    }
  }

  void _connect() {
    if (_disposed) return;
    _sub?.cancel();
    _sub = ref
        .read(repoProvider)
        .orderEvents()
        .listen(
          (json) => _onEvent(Order.fromJson(json)),
          onError: (_) => _dropped(),
          onDone: _dropped,
          cancelOnError: true,
        );
    // The stream sends nothing until a ticket changes; treat a connection that
    // has not failed within a moment as up.
    Timer(const Duration(seconds: 2), () {
      if (_disposed || _sub == null) return;
      if (!state.live) {
        final wasDown = _attempt > 0;
        _attempt = 0;
        state = state.copyWith(live: true);
        if (wasDown) refresh().catchError((_) {});
      }
    });
  }

  void _dropped() {
    if (_disposed) return;
    _sub = null;
    state = state.copyWith(live: false);
    _attempt += 1;
    final wait = Duration(seconds: math.min(30, 2 * _attempt));
    _retry?.cancel();
    _retry = Timer(wait, _connect);
  }

  /// Called when the app comes back to the foreground: the socket may have
  /// died silently while the phone slept.
  void resumed() {
    if (_disposed) return;
    refresh().catchError((_) {});
    _connect();
  }

  void _onEvent(Order order) {
    final known = state.orders.any((o) => o.id == order.id);
    // Pending app orders ring through the pending alert's own alarm instead.
    if (!known && order.status == OrderStatus.newOrder && _creating == 0) {
      _chime();
    }
    state = state.copyWith(orders: _upsert(state.orders, order));
  }

  void _chime() {
    if (!ref.read(alertsOnProvider)) return;
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.mediumImpact();
  }

  static List<Order> _upsert(List<Order> list, Order order) {
    final i = list.indexWhere((o) => o.id == order.id);
    if (i < 0) return [order, ...list];
    return [...list]..[i] = order;
  }

  /// Moves a ticket along. When the server says it moved without us (timed
  /// out, or another screen got there first), the board shows what it is now
  /// and the error still reaches the caller.
  Future<Order> setStatus(String id, OrderStatus status) async {
    try {
      final updated = await ref.read(repoProvider).setStatus(id, status);
      state = state.copyWith(orders: _upsert(state.orders, updated));
      return updated;
    } on ApiException catch (e) {
      if (e.code == ApiCode.orderExpired) {
        final current = state.orders.where((o) => o.id == id).firstOrNull;
        if (current != null) {
          state = state.copyWith(
            orders: _upsert(state.orders, current.timedOut()),
          );
        }
      } else if (e.code == ApiCode.orderChanged && e.body?['order'] is Json) {
        state = state.copyWith(
          orders: _upsert(
            state.orders,
            Order.fromJson(e.body!['order'] as Json),
          ),
        );
      }
      rethrow;
    }
  }

  Future<Order> createOrder({
    required Channel channel,
    required String customerName,
    required String customerPhone,
    required String note,
    required Map<String, int> lines,
  }) async {
    _creating += 1;
    try {
      final order = await ref
          .read(repoProvider)
          .createOrder(
            channel: channel,
            customerName: customerName,
            customerPhone: customerPhone,
            note: note,
            lines: lines,
          );
      state = state.copyWith(orders: _upsert(state.orders, order));
      return order;
    } finally {
      _creating -= 1;
    }
  }
}

final boardProvider = NotifierProvider<BoardController, BoardState>(
  BoardController.new,
);
