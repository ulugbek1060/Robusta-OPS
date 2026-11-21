import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/api/token_storage.dart';
import '../core/notifications/notification_service.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/cart_repository.dart';
import '../data/repositories/menu_repository.dart';
import '../data/repositories/orders_repository.dart';
import '../data/repositories/profile_repository.dart';
import '../data/repositories/push_repository.dart';
import 'language_state.dart';
import 'session.dart';

final tokenStorageProvider = Provider<TokenStorage>(
  (_) => SecureTokenStorage(),
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    tokens: ref.watch(tokenStorageProvider),
    // A 401 after sign-in means the token expired or was revoked (the client already cleared it).
    onUnauthorized: () => ref.read(sessionProvider.notifier).expired(),
    // A cart/order call says the profile is incomplete: fall back to the profile screen.
    onProfileIncomplete: () =>
        ref.read(sessionProvider.notifier).profileIncomplete(),
    language: () => ref.read(languageProvider).code,
  ),
);

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  ),
);

final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
  ),
);

final menuRepositoryProvider = Provider(
  (ref) => MenuRepository(ref.watch(apiClientProvider)),
);

final cartRepositoryProvider = Provider(
  (ref) => CartRepository(ref.watch(apiClientProvider)),
);

final ordersRepositoryProvider = Provider(
  (ref) => OrdersRepository(ref.watch(apiClientProvider)),
);

final pushRepositoryProvider = Provider(
  (ref) => PushRepository(ref.watch(apiClientProvider)),
);

/// One instance for the app's lifetime; `start()` is idempotent so callers
/// (e.g. AppGate.initState) don't need to guard against re-entry. Overridden in
/// tests, which have no Firebase and no notification plugin.
final notificationServiceProvider = Provider<NotificationService>(
  (_) => NotificationService(),
);
