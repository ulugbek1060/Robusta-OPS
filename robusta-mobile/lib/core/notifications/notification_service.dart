import 'dart:async';
import 'dart:developer' as developer;
import 'dart:ui' show Color;

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../i18n/strings.dart';
import 'order_push.dart';

/// Must run as a top-level (or static) function: FCM calls it in a background
/// isolate, which has no access to `main()`'s state.
///
/// Register it before `runApp` with `FirebaseMessaging.onBackgroundMessage`.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Order-status pushes carry a `notification` block, so the OS shows them by
  // itself while the app is backgrounded or killed. Nothing to do here but log:
  // the order screens reload from the API when the app comes back.
  developer.log(
    'Background message received: ${message.messageId}',
    name: 'push',
  );
}

/// The platform side of order-status pushes: the `order_status` channel, the OS
/// permission, the FCM token, and the notification the app shows itself while it
/// is in the foreground.
///
/// Talking to the server lives in `PushController` (lib/state/push_state.dart);
/// this class knows nothing about the session. Tests replace it with a fake so no
/// plugin is touched — every method below is meant to be overridden.
class NotificationService {
  /// Exactly what the server sets as `android.notification.channelId`. A channel
  /// created under any other id means Android 8+ drops the notification into a
  /// fallback channel — keep this in step with the manifest's default channel.
  static const channelId = OrderPush.type;

  static const _channel = AndroidNotificationChannel(
    channelId,
    // Creating the channel again under the same id renames it on existing installs.
    'Order updates',
    description: 'Confirmed, ready for pickup, picked up or cancelled',
    importance: Importance.high,
  );

  final _localNotifications = FlutterLocalNotificationsPlugin();
  final _foreground = StreamController<OrderPush>.broadcast();
  final _opened = StreamController<OrderPush>.broadcast();
  final _tokens = StreamController<String>.broadcast();
  bool _started = false;

  /// Order pushes that arrived while the app was in the foreground. Android never
  /// shows those by itself, so whoever listens decides between refreshing an open
  /// screen and calling [show].
  Stream<OrderPush> get foreground => _foreground.stream;

  /// Order pushes the user tapped: while the app was in the background, on the
  /// notification the app showed itself, or the cold start that a tap caused.
  Stream<OrderPush> get opened => _opened.stream;

  /// Each token Firebase rotates to. The one in use comes from [token].
  Stream<String> get tokens => _tokens.stream;

  /// Creates the channel and wires up the FCM listeners. Asks for nothing and
  /// fetches no token: [requestPermission] and [token] do that, at a moment the
  /// app chooses. Idempotent.
  ///
  /// Subscribe to the streams above *before* calling this: a tap that cold-started
  /// the app is delivered here, once.
  Future<void> start() async {
    if (_started) return;
    _started = true;

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
    await _localNotifications.initialize(
      settings: const InitializationSettings(
        // White silhouette of the logo: Android draws small icons from alpha only,
        // so the full-colour launcher icon would show as a grey blob.
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        // The plugin asks for permission here by default; [requestPermission]
        // does that later, after the first order.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: _onLocalNotificationTap,
    );

    final messaging = FirebaseMessaging.instance;
    // Left off on purpose: while the app is open it decides for itself, on both
    // platforms, between refreshing the order on screen, an in-app banner and
    // [show]. With iOS presenting it too, the customer would see it twice.
    await messaging.setForegroundNotificationPresentationOptions(
      alert: false,
      badge: false,
      sound: false,
    );

    messaging.onTokenRefresh.listen(_tokens.add);
    FirebaseMessaging.onMessage.listen((m) => _emit(_foreground, m));
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _emit(_opened, m));
    // A tap on a notification shown while the app was killed: the message that
    // started it is waiting here.
    final initial = await messaging.getInitialMessage();
    if (initial != null) _emit(_opened, initial);
  }

  /// Whether the OS currently lets the app show notifications.
  Future<bool> permissionGranted() async =>
      _granted(await FirebaseMessaging.instance.getNotificationSettings());

  /// Shows the system permission dialog (`POST_NOTIFICATIONS` on Android 13+,
  /// APNs on iOS). The OS shows it once per install, so ask when the reason is
  /// obvious — see `PushController.askedForPermission`.
  Future<bool> requestPermission() async => _granted(
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    ),
  );

  bool _granted(NotificationSettings settings) =>
      settings.authorizationStatus == AuthorizationStatus.authorized ||
      settings.authorizationStatus == AuthorizationStatus.provisional;

  /// This device's FCM token, or `null` when there is none to be had (permission
  /// refused, a simulator, or APNs not answering).
  Future<String?> token() async {
    final messaging = FirebaseMessaging.instance;
    // iOS: requestPermission() returning doesn't mean the APNs token has reached
    // the device yet (it arrives async from Apple); getToken() throws
    // apns-token-not-set if called too early. Poll briefly for it.
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      for (var i = 0; i < 10 && await messaging.getAPNSToken() == null; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    try {
      return await messaging.getToken();
    } on FirebaseException catch (e) {
      // Simulators (and a device before its first successful APNs registration)
      // never get an APNs token; don't crash the app over it. [tokens] still
      // picks one up if/when it arrives.
      developer.log('getToken failed: ${e.code}', name: 'push');
      return null;
    }
  }

  /// Shows an order push as a notification, tagged so the next step of the same
  /// order replaces it instead of stacking.
  ///
  /// The server's title and body are shown as they are, so its wording can change
  /// without an app release; the fallback is only for a push that lost them.
  ///
  /// [strings] puts that fallback in the app's language.
  Future<void> show(OrderPush push, S strings) async {
    await _localNotifications.show(
      // Android replaces a notification with the same tag *and* id, and FCM posts
      // its own with id 0 — so this one and the system's replace each other.
      // iOS keys on the id alone, so there it has to differ per order.
      id: defaultTargetPlatform == TargetPlatform.android
          ? 0
          : push.tag.hashCode,
      title: push.title ?? strings.orderNumber(push.orderId),
      body: push.body ?? strings.orderUpdated,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          tag: push.tag,
          color: const Color(0xFF4D692F),
        ),
        iOS: DarwinNotificationDetails(threadIdentifier: push.tag),
      ),
      payload: push.orderId,
    );
  }

  /// The sinks behind [foreground], [opened] and [tokens]. A fake in a test feeds
  /// these to act out a push arriving, a tap, or a rotated token.
  @protected
  StreamController<OrderPush> get foregroundSink => _foreground;

  @protected
  StreamController<OrderPush> get openedSink => _opened;

  @protected
  StreamController<String> get tokenSink => _tokens;

  void _emit(StreamController<OrderPush> to, RemoteMessage message) {
    final push = OrderPush.parse(
      message.data,
      title: message.notification?.title,
      body: message.notification?.body,
    );
    // Not an order-status push: another feature's, or a malformed one.
    if (push == null) return;
    to.add(push);
  }

  void _onLocalNotificationTap(NotificationResponse response) {
    // [show] puts the order id in the payload; there is nothing else to read.
    final orderId = response.payload;
    if (orderId == null || orderId.isEmpty) return;
    _opened.add(OrderPush(orderId: orderId));
  }
}
