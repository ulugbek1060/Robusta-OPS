import 'package:robustamobile/core/i18n/strings.dart';
import 'package:robustamobile/core/notifications/notification_service.dart';
import 'package:robustamobile/core/notifications/order_push.dart';

/// Stands in for [NotificationService] so a widget test touches no Firebase and no
/// notification plugin, and can act out a push arriving or being tapped.
class FakeNotificationService extends NotificationService {
  FakeNotificationService({this.granted = true, this.fcmToken = 'fcm-tok'});

  /// What the OS answers; [requestPermission] sets it to [grantWhenAsked].
  /// Granted by default, which keeps the first-order permission prompt out of the
  /// tests that are not about it.
  bool granted;
  bool grantWhenAsked = true;
  String? fcmToken;

  bool started = false;
  var permissionRequests = 0;

  /// Notifications the app showed itself, newest last.
  final shown = <OrderPush>[];

  @override
  Future<void> start() async => started = true;

  @override
  Future<bool> permissionGranted() async => granted;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return granted = grantWhenAsked;
  }

  @override
  Future<String?> token() async => granted ? fcmToken : null;

  @override
  Future<void> show(OrderPush push, S strings) async => shown.add(push);

  /// A push arriving while the app is open.
  void arrive(OrderPush push) => foregroundSink.add(push);

  /// A push the user tapped, in the background or on a cold start.
  void tap(OrderPush push) => openedSink.add(push);

  /// Firebase rotated the token.
  void rotateToken(String token) {
    fcmToken = token;
    tokenSink.add(token);
  }
}
