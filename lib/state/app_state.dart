import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n/app_lang.dart';
import '../data/models/banner.dart';
import '../data/models/menu.dart';
import 'branch_state.dart';
import 'language_state.dart';
import 'providers.dart';
import 'session.dart';

/// Overridden in `main()` once SharedPreferences has loaded.
final prefsProvider = Provider<SharedPreferences>(
  (_) => throw UnimplementedError('prefsProvider must be overridden'),
);

class OnboardedController extends Notifier<bool> {
  static const _key = 'onboarded';

  @override
  bool build() => ref.read(prefsProvider).getBool(_key) ?? false;

  void complete() {
    state = true;
    ref.read(prefsProvider).setBool(_key, true);
  }
}

final onboardedProvider = NotifierProvider<OnboardedController, bool>(
  OnboardedController.new,
);

/// Selected bottom-nav tab: 0 home, 1 cart, 2 saved, 3 profile.
class TabIndex extends Notifier<int> {
  @override
  int build() => 0;

  void go(int i) => state = i;
}

final tabIndexProvider = NotifierProvider<TabIndex, int>(TabIndex.new);

/// Device-local favourites, kept per account. The API has no favourites endpoint.
class FavoritesController extends Notifier<Set<String>> {
  String get _key =>
      'favorites_${ref.read(sessionProvider).profile?.id ?? 'guest'}';

  @override
  Set<String> build() {
    ref.watch(sessionProvider.select((s) => s.profile?.id));
    return (ref.read(prefsProvider).getStringList(_key) ?? const []).toSet();
  }

  void toggle(String menuItemId) {
    final next = {...state};
    if (!next.remove(menuItemId)) next.add(menuItemId);
    state = next;
    ref.read(prefsProvider).setStringList(_key, next.toList());
  }
}

final favoritesProvider = NotifierProvider<FavoritesController, Set<String>>(
  FavoritesController.new,
);

// ---- Menu -----------------------------------------------------------------

/// The whole menu in one call. Categories and search are applied on the device.
/// Once the cart has a branch, it is that branch's menu at its prices
/// (docs/branches-plan.md); before then, the chain's.
final menuProvider = FutureProvider<List<MenuItem>>((ref) {
  final branchId = ref.watch(currentBranchProvider.select((b) => b?.id));
  return ref.watch(menuRepositoryProvider).fullMenu(branchId: branchId);
});

/// The "Top sellers" row on home: best sellers at the cart's branch (or across
/// the chain before one is chosen), topped up with the system's picks.
final topSellersProvider = FutureProvider<List<TopSeller>>((ref) {
  final branchId = ref.watch(currentBranchProvider.select((b) => b?.id));
  return ref.watch(menuRepositoryProvider).topSellers(branchId: branchId);
});

/// The banner row on home (docs/banners.md): live banners for the cart's
/// branch, or the every-branch ones before one is chosen. Refetched when the
/// language changes, since a banner may have a picture per language.
final bannersProvider = FutureProvider<List<HomeBanner>>((ref) {
  final branchId = ref.watch(currentBranchProvider.select((b) => b?.id));
  ref.watch(languageProvider);
  return ref.watch(menuRepositoryProvider).banners(branchId: branchId);
});

/// What one branch sells, at its prices — its page in the app.
final branchMenuProvider = FutureProvider.family<List<MenuItem>, String>(
  (ref, branchId) =>
      ref.watch(menuRepositoryProvider).fullMenu(branchId: branchId),
);

/// One branch with its profile, fresh from the server.
final branchProvider = FutureProvider.family<Branch, String>(
  (ref, id) => ref.watch(menuRepositoryProvider).branch(id),
);

final branchesProvider = FutureProvider<List<Branch>>(
  (ref) => ref.watch(menuRepositoryProvider).branches(),
);

class MenuSearch extends Notifier<String> {
  @override
  String build() => '';

  void set(String q) => state = q;
}

final menuSearchProvider = NotifierProvider<MenuSearch, String>(MenuSearch.new);

bool matchesQuery(MenuItem i, String q) {
  final needle = q.trim().toLowerCase();
  if (needle.isEmpty) return true;
  return [
    i.name,
    // Any language's word for the category finds it, whichever the app is in.
    for (final lang in AppLang.values) i.category?.labelIn(lang),
    i.origin,
    i.description,
  ].whereType<String>().any((s) => s.toLowerCase().contains(needle));
}
