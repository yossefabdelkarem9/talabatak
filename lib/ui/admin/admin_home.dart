import 'package:flutter/material.dart';

import '../shared/account_view.dart';
import '../shared/role_shell.dart';
import 'accounts_tab.dart';
import 'orders_tab.dart';
import 'overview_tab.dart';
import 'people_tab.dart';
import 'settings_tab.dart';

class AdminHome extends StatelessWidget {
  const AdminHome({super.key});

  @override
  Widget build(BuildContext context) => RoleShell(
        tabs: [
          ShellTab('الطلبات', Icons.receipt_long_rounded, (_) => const AdminOrdersTab()),
          ShellTab('الأشخاص', Icons.groups_rounded, (_) => const PeopleTab()),
          ShellTab('الحسابات', Icons.account_balance_wallet_rounded, (_) => const AccountsTab()),
          ShellTab('الإعدادات', Icons.tune_rounded, (_) => const SettingsTab()),
          ShellTab('المتابعة', Icons.insights_rounded, (_) => const OverviewTab()),
          ShellTab('حسابي', Icons.person_rounded, (_) => const AccountView()),
        ],
      );
}
