import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/app_icons.dart';

import '../../core/i18n/strings.dart';
import '../../core/phone_format.dart';
import '../../data/models.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/paged_list.dart';
import 'customer_detail_screen.dart';

/// This branch's customers (branches keep separate loyalty balances).
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  final _list = GlobalKey<PagedListState<Customer>>();
  String _q = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _search(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      setState(() => _q = v);
      _list.currentState?.reload();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(titleSpacing: AppSpace.page, title: Text(s.navCustomers)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.sm,
            ),
            child: SearchField(hint: s.customersSearch, onChanged: _search),
          ),
          Expanded(
            child: PagedList<Customer>(
              key: _list,
              load: (page) =>
                  ref.read(repoProvider).customers(page: page, q: _q),
              empty: EmptyState(icon: AppIcons.users, text: s.customersEmpty),
              itemBuilder: (context, c) => CustomerTile(
                customer: c,
                onTap: () async {
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => CustomerDetailScreen(id: c.id),
                    ),
                  );
                  if (changed == true) _list.currentState?.reload();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CustomerTile extends StatelessWidget {
  const CustomerTile({super.key, required this.customer, this.onTap});

  final Customer customer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = customer;
    final tier = Tier.of(c.loyaltyPoints);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: context.colors.sage,
        foregroundColor: context.colors.forest,
        child: Text(
          c.name.isEmpty ? '?' : c.name.characters.first.toUpperCase(),
          style: display(AppFont.titleMd),
        ),
      ),
      title: Text(
        c.name,
        style: sans(fontSize: AppFont.title, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        formatPhone(c.phone),
        style: sans(fontSize: AppFont.body, color: context.colors.muted),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            s.pts(c.loyaltyPoints),
            style: sans(fontSize: AppFont.bodyMd, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpace.xxs),
          Tag(
            s.tier(tier),
            tone: tier == Tier.gold ? TagTone.amber : TagTone.accent,
          ),
        ],
      ),
    );
  }
}
