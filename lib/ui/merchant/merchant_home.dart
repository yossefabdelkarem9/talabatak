import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/catalog_repository.dart';
import '../../models/catalog.dart';
import '../../state/session.dart';
import '../shared/account_view.dart';
import '../shared/role_shell.dart';
import '../shared/wallet_view.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import 'menu_tab.dart';
import 'store_orders_tab.dart';
import 'store_settings_tab.dart';

class MerchantHome extends StatelessWidget {
  const MerchantHome({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    if (uid == null) return const Scaffold();
    return StreamView<Store?>(
      id: uid,
      stream: () => sl<CatalogRepository>().watchStore(uid),
      loading: const Scaffold(body: LoadingView()),
      builder: (_, store) => RoleShell(
        title: store?.name,
        banner: store == null ? null : _OpenSwitch(store),
        tabs: [
          ShellTab('الطلبات', Icons.receipt_long_rounded, (_) => StoreOrdersTab(storeId: uid)),
          ShellTab(
            'المنيو',
            Icons.menu_book_rounded,
            (_) => store == null ? const _NoStore() : MenuTab(store: store),
          ),
          ShellTab('الرصيد', Icons.account_balance_wallet_rounded, (_) => WalletView(accountId: uid)),
          ShellTab(
            'المتجر',
            Icons.storefront_rounded,
            (_) => store == null ? const _NoStore() : StoreSettingsTab(store: store),
          ),
          ShellTab('حسابي', Icons.person_rounded, (_) => const AccountView()),
        ],
      ),
    );
  }
}

class _NoStore extends StatelessWidget {
  const _NoStore();

  @override
  Widget build(BuildContext context) => const MessageView(
    icon: Icons.storefront_rounded,
    title: 'لا يوجد متجر على هذا الحساب',
    message: 'تواصل مع الإدارة',
  );
}

/// Always visible: whether customers can order right now.
class _OpenSwitch extends StatelessWidget {
  const _OpenSwitch(this.store);

  final Store store;

  @override
  Widget build(BuildContext context) => Material(
    color: store.isOpen ? AppColors.successBg : AppColors.errorBg,
    child: SwitchListTile(
      dense: true,
      title: Text(
        store.isOpen
            ? 'المتجر مفتوح ويستقبل طلبات'
            : store.switchedOn
            ? 'خارج مواعيد العمل، يفتح تلقائيًا في موعده'
            : 'المتجر مغلق ولا يستقبل طلبات',
        style: AppTypography.titleSmall,
      ),
      value: store.switchedOn,
      onChanged: (v) =>
          tryAction(context, () => sl<CatalogRepository>().updateStore(store.id, {'isOpen': v})),
    ),
  );
}
