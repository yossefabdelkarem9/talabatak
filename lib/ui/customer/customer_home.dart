import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/session.dart';
import '../shared/account_view.dart';
import 'home_tab.dart';
import 'orders_tab.dart';
import 'widgets/cart_bar.dart';

class CustomerHome extends StatefulWidget {
  const CustomerHome({super.key});

  @override
  State<CustomerHome> createState() => _CustomerHomeState();
}

class _CustomerHomeState extends State<CustomerHome> {
  int _tab = 0;
  final _opened = {0};

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    if (uid == null) return const Scaffold();
    // A tab loads its data the first time it is opened, then stays alive.
    Widget lazy(int i, Widget child) => _opened.contains(i) ? child : const SizedBox.shrink();

    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            HomeTab(uid: uid),
            lazy(1, OrdersTab(uid: uid)),
            lazy(2, const AccountView()),
          ],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_tab == 0) const CartBar(),
          NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() {
              _opened.add(i);
              _tab = i;
            }),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.storefront_rounded), label: 'الرئيسية'),
              NavigationDestination(icon: Icon(Icons.receipt_long_rounded), label: 'طلباتي'),
              NavigationDestination(icon: Icon(Icons.person_rounded), label: 'حسابي'),
            ],
          ),
        ],
      ),
    );
  }
}
