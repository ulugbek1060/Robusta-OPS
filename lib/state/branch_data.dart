import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models.dart';
import 'providers.dart';
import 'session.dart';

/// This branch's menu: the chain items and the branch's own. Staff switch an
/// item or a size on or off for this branch only (the server keeps it per
/// branch), and add, edit and delete the branch's own items; the
/// counter-order picker reads it too.
class MenuController extends AsyncNotifier<List<MenuItem>> {
  @override
  Future<List<MenuItem>> build() {
    ref.watch(sessionProvider.select((s) => s.staff?.workerId));
    return ref.read(repoProvider).menu();
  }

  Future<void> reload() async {
    state = await AsyncValue.guard(() => ref.read(repoProvider).menu());
  }

  Future<MenuItem> setAvailable(MenuItem item, bool available) async =>
      _replace(await ref.read(repoProvider).setAvailable(item.id, available));

  Future<MenuItem> setSizeEnabled(
    MenuItem item,
    String sizeId,
    bool enabled,
  ) async => _replace(
    await ref.read(repoProvider).setSizeEnabled(item.id, sizeId, enabled),
  );

  Future<MenuItem> create(MenuItemDraft draft) async {
    final item = await ref.read(repoProvider).createMenuItem(draft);
    final list = state.value;
    if (list != null) state = AsyncData([...list, item]);
    return item;
  }

  Future<MenuItem> edit(MenuItem item, MenuItemDraft draft) async =>
      _replace(await ref.read(repoProvider).updateMenuItem(item.id, draft));

  Future<MenuItem> setPhoto(MenuItem item, String filePath) async =>
      _replace(await ref.read(repoProvider).uploadMenuImage(item.id, filePath));

  Future<MenuItem> removePhoto(MenuItem item) async =>
      _replace(await ref.read(repoProvider).removeMenuImage(item.id));

  Future<void> delete(MenuItem item) async {
    await ref.read(repoProvider).deleteMenuItem(item.id);
    final list = state.value;
    if (list != null) {
      state = AsyncData([
        for (final m in list)
          if (m.id != item.id) m,
      ]);
    }
  }

  MenuItem _replace(MenuItem updated) {
    final list = state.value;
    if (list != null) {
      state = AsyncData([
        for (final m in list) m.id == updated.id ? updated : m,
      ]);
    }
    return updated;
  }
}

final menuProvider = AsyncNotifierProvider<MenuController, List<MenuItem>>(
  MenuController.new,
);

/// This branch's own settings (`/admin/store`).
class StoreController extends AsyncNotifier<Branch> {
  @override
  Future<Branch> build() {
    ref.watch(sessionProvider.select((s) => s.staff?.workerId));
    return ref.read(repoProvider).store();
  }

  Future<void> save({
    required String name,
    required String address,
    required String phone,
    required String opensAt,
    required String closesAt,
    required bool isOpen,
  }) async {
    state = AsyncData(
      await ref
          .read(repoProvider)
          .updateStore(
            name: name,
            address: address,
            phone: phone,
            opensAt: opensAt,
            closesAt: closesAt,
            isOpen: isOpen,
          ),
    );
  }
}

final storeProvider = AsyncNotifierProvider<StoreController, Branch>(
  StoreController.new,
);

final analyticsProvider = FutureProvider.autoDispose
    .family<AnalyticsSummary, int>(
      (ref, days) => ref.watch(repoProvider).analytics(days),
    );

/// Every customer of the branch, for the loyalty screen.
final allCustomersProvider = FutureProvider.autoDispose<List<Customer>>(
  (ref) => ref.watch(repoProvider).allCustomers(),
);
