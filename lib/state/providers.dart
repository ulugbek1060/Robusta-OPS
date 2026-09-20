import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_client.dart';
import '../core/api/token_storage.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/cart_repository.dart';
import '../data/repositories/menu_repository.dart';
import '../data/repositories/orders_repository.dart';
import '../data/repositories/profile_repository.dart';
import 'session.dart';

final tokenStorageProvider = Provider<TokenStorage>(
  (_) => SecureTokenStorage(),
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    tokens: ref.watch(tokenStorageProvider),
    // A 401 after sign-in means the token expired or was revoked (the client already cleared it).
    onUnauthorized: () => ref.read(sessionProvider.notifier).expired(),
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
