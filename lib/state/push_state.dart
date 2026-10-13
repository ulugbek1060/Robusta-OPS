import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../core/i18n/strings.dart';
import '../core/notifications/device_id.dart';
import '../core/notifications/order_push.dart';
import 'app_state.dart';
import 'language_state.dart';
import 'orders_state.dart';
import 'providers.dart';
import 'session.dart';

class PushState {
  const PushState({
    this.enabled = true,
    this.granted = false,
    this.registered = false,
  });

  /// The app's own switch (Profile → Order notifications), remembered on the device.
  final bool enabled;

  /// Whether the OS lets the app show notifications.
  final bool granted;

  /// The server has this device's current token.
  final bool registered;

  /// What the switch shows: a push only arrives when all three hold.
  bool get on => enabled && granted && registered;

  PushState copyWith({bool? enabled, bool? granted, bool? registered}) =>
      PushState(
        enabled: enabled ?? this.enabled,
        granted: granted ?? this.granted,
        registered: registered ?? this.registered,
      );
}

/// Keeps the server's idea of this device in step with the session, and turns an
/// incoming order-status push into a screen refresh, a notification, or a tap to
/// follow. See docs/mobile-order-status-push.md.
class PushController extends Notifier<PushState> {
  static const _enabledKey = 'push_enabled';
  static const _askedKey = 'push_permission_asked';

  String? _token;
  bool _started = false;

  @override
  PushState build() {
    // `PUT /push/token` attaches this device to whoever's bearer token sent it, so
    // it has to run again on every change of hands: the guest token at launch,
    // sign-in, and the fresh guest token after logout or account deletion (both
    // drop the account's devices on the server, this one included).
    ref.listen(sessionProvider.select((s) => s.status), (_, status) {
      if (_hasToken(status)) _register();
    });
    // Pushes go out long after the app's last request, so the server keeps the
    // language with the device; a switch has to reach it the same way.
    ref.listen(languageProvider, (_, _) => _register());
    return PushState(
      enabled: ref.read(prefsProvider).getBool(_enabledKey) ?? true,
    );
  }

  /// Every status but [SessionStatus.unknown] holds a bearer token — including
  /// `needsProfile`, which `PUT /push/token` accepts (it is not a shopping call).
  static bool _hasToken(SessionStatus status) =>
      status != SessionStatus.unknown;

  /// Only these two reach the server; anything else (a desktop or web build, a
  /// test) has no push to register.
  static String? get _platform {
    if (kIsWeb) return null;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };
  }

  /// Call once at launch, before or after the session bootstrap — the order does
  /// not matter, registration waits for a bearer token either way.
  ///
  /// Asks for nothing: the permission dialog comes later, from
  /// [askForPermission], when the user has an order to be notified about.
  Future<void> start() async {
    if (_started) return;
    _started = true;

    final service = ref.read(notificationServiceProvider);
    // Subscribed before start(): a tap that cold-started the app is delivered once.
    final subscriptions = [
      service.foreground.listen(_onForeground),
      service.opened.listen(_onOpened),
      service.tokens.listen((token) {
        _token = token;
        _register();
      }),
    ];
    // Only reached when the whole scope goes; without it a late push would reach
    // for providers that are already gone.
    ref.onDispose(() {
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    });
    await service.start();

    state = state.copyWith(granted: await service.permissionGranted());
    // Without permission there is no token worth having (and on iOS none at all);
    // the app registers as soon as permission is given.
    if (state.granted && state.enabled) await _refreshToken();
  }

  /// Whether to offer the notification prompt — the OS shows its dialog once per
  /// install, so the app spends it on a moment that explains itself (right after
  /// the first order). The Profile switch is the way back for everyone else.
  bool get canAskForPermission =>
      state.enabled &&
      !state.granted &&
      _platform != null &&
      !(ref.read(prefsProvider).getBool(_askedKey) ?? false);

  /// Shows the system dialog, then registers if it was granted. Remembers that it
  /// asked, whatever the answer, so a declined prompt does not come back.
  Future<bool> askForPermission() async {
    ref.read(prefsProvider).setBool(_askedKey, true);
    final granted = await ref
        .read(notificationServiceProvider)
        .requestPermission();
    state = state.copyWith(granted: granted);
    if (granted) await _refreshToken();
    return granted;
  }

  /// The user turned the prompt down before the OS dialog: don't ask again.
  void declinePermission() => ref.read(prefsProvider).setBool(_askedKey, true);

  /// The Profile switch. Turning it off tells the server to stop sending to this
  /// device; turning it on asks for permission first if it is still missing.
  Future<void> setEnabled(bool enabled) async {
    ref.read(prefsProvider).setBool(_enabledKey, enabled);
    state = state.copyWith(enabled: enabled);
    if (!enabled) return _unregister();

    // askForPermission registers by itself when the answer is yes; when it is no,
    // the switch stays visibly off (`PushState.on` needs the permission too).
    if (!state.granted) {
      await askForPermission();
      return;
    }
    await _refreshToken();
  }

  Future<void> _refreshToken() async {
    _token = await ref.read(notificationServiceProvider).token();
    await _register();
  }

  Future<void> _register() async {
    final token = _token;
    final platform = _platform;
    if (token == null || platform == null || !state.enabled) return;
    if (!_hasToken(ref.read(sessionProvider).status)) return;

    try {
      await ref
          .read(pushRepositoryProvider)
          .register(
            deviceId: deviceId(ref.read(prefsProvider)),
            token: token,
            platform: platform,
            lang: ref.read(languageProvider).code,
          );
      state = state.copyWith(registered: true);
    } on ApiException catch (e) {
      // Nothing for the user to do or see: the next launch, the next token, or the
      // next sign-in tries again. A 401 has already sent the session looking for a
      // new token, which lands back here.
      state = state.copyWith(registered: false);
      developer.log('register failed: $e', name: 'push');
    }
  }

  Future<void> _unregister() async {
    // Sent even when this run never managed to register: the row the server has may
    // be from an earlier launch, and deleting one that is not there is a no-op.
    if (!_hasToken(ref.read(sessionProvider).status)) return;
    try {
      await ref
          .read(pushRepositoryProvider)
          .unregister(deviceId(ref.read(prefsProvider)));
      state = state.copyWith(registered: false);
    } on ApiException catch (e) {
      developer.log('unregister failed: $e', name: 'push');
    }
  }

  /// A push that arrived while the app was open. The push itself is only a hint,
  /// so this reloads the order from the API instead of trusting `data.status`.
  void _onForeground(OrderPush push) {
    ref.invalidate(ordersProvider);
    ref.invalidate(orderTrackingProvider(push.orderId));
    // The screen for that order is already on top and has just been told to
    // reload: a notification over it would say nothing new.
    if (ref.read(visibleOrderProvider) == push.orderId) return;
    if (!state.enabled) return;
    // "Not accepted" wants the customer back in the app they are already using,
    // so it is a banner there with Try again; every other step (confirmed, ready,
    // picked up, cancelled by staff) is a notification they can act on later.
    if (push.notAccepted) {
      ref.read(orderBannerProvider.notifier).show(push);
    } else {
      ref
          .read(notificationServiceProvider)
          .show(push, S(ref.read(languageProvider)));
    }
  }

  /// A tapped push. The shell opens the order once it is mounted and the session
  /// has a token, so this only has to remember which one.
  void _onOpened(OrderPush push) =>
      ref.read(pendingOrderProvider.notifier).set(push.orderId);
}

final pushProvider = NotifierProvider<PushController, PushState>(
  PushController.new,
);

/// The order a tapped push asked for, until a screen takes it with [PendingOrder.take].
/// Held rather than acted on: a tap can cold-start the app, long before there is a
/// navigator or a token to load the order with.
class PendingOrder extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String orderId) => state = orderId;

  String? take() {
    final orderId = state;
    state = null;
    return orderId;
  }
}

final pendingOrderProvider = NotifierProvider<PendingOrder, String?>(
  PendingOrder.new,
);

/// A foreground push for the shell to show as an in-app banner; tapping it opens
/// the order. Cleared by whoever shows it.
class OrderBanner extends Notifier<OrderPush?> {
  @override
  OrderPush? build() => null;

  void show(OrderPush push) => state = push;

  OrderPush? take() {
    final push = state;
    state = null;
    return push;
  }
}

final orderBannerProvider = NotifierProvider<OrderBanner, OrderPush?>(
  OrderBanner.new,
);

/// The order whose screen is on top, if any: a foreground push for that same order
/// refreshes the screen instead of notifying over it.
class VisibleOrder extends Notifier<String?> {
  @override
  String? build() => null;

  void show(String orderId) {
    if (ref.mounted) state = orderId;
  }

  /// Ignores a screen that was already replaced by another order's — and the app
  /// shutting down, since the screens report themselves a microtask late.
  void hide(String orderId) {
    if (ref.mounted && state == orderId) state = null;
  }
}

final visibleOrderProvider = NotifierProvider<VisibleOrder, String?>(
  VisibleOrder.new,
);
