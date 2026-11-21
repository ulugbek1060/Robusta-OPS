import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/menu.dart';
import 'cart_state.dart';

/// The branch preparing the current cart's order, or `null` when none is chosen yet.
/// Chosen (or changed) on the cart screen with `PUT /cart/branch` — see
/// [CartController.setBranch] — not before browsing, and the server remembers it with the cart
/// across app restarts, so there is nothing to resolve or persist on the device.
final currentBranchProvider = Provider<Branch?>(
  (ref) => ref.watch(cartProvider.select((c) => c.value?.branch)),
);
