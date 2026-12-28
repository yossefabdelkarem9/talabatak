import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/order_repository.dart';
import '../../models/admin.dart';
import '../../models/order.dart';
import '../../state/session.dart';
import '../shared/account_view.dart';
import '../shared/role_shell.dart';
import '../shared/wallet_view.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import 'offers_view.dart';
import 'trip_view.dart';

class DriverHome extends StatelessWidget {
  const DriverHome({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.select<Session, String?>((s) => s.uid);
    if (uid == null) return const Scaffold();
    return RoleShell(
      tabs: [
        ShellTab('الطلبات', Icons.delivery_dining_rounded, (_) => _Work(uid: uid)),
        ShellTab('حسابي المالي', Icons.account_balance_wallet_rounded, (_) => WalletView(accountId: uid)),
        ShellTab('السجل', Icons.history_rounded, (_) => _History(uid: uid)),
        ShellTab('حسابي', Icons.person_rounded, (_) => const AccountView()),
      ],
    );
  }
}

/// Either the running trip, or the list of orders waiting for a driver.
class _Work extends StatelessWidget {
  const _Work({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) {
    final orders = sl<OrderRepository>();
    return StreamView<DriverInfo?>(
      id: uid,
      stream: () => orders.watchDriver(uid),
      builder: (context, me) {
        if (me == null || !me.isActive) {
          return const MessageView(
            icon: Icons.block_rounded,
            title: 'حساب السائق غير مفعّل',
            message: 'تواصل مع الإدارة',
          );
        }
        final tripId = me.activeOrderId;
        if (tripId != null) return TripView(key: ValueKey(tripId), orderId: tripId);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: PageWidth(child: _OnlineSwitch(uid: uid, isOnline: me.isOnline)),
            ),
            Expanded(
              child: me.isOnline
                  ? const OffersView()
                  : const MessageView(
                      icon: Icons.bedtime_rounded,
                      title: 'أنت غير متاح الآن',
                      message: 'فعّل حالة «متاح» لتظهر لك الطلبات',
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _OnlineSwitch extends StatelessWidget {
  const _OnlineSwitch({required this.uid, required this.isOnline});

  final String uid;
  final bool isOnline;

  @override
  Widget build(BuildContext context) => Panel(
        padding: EdgeInsets.zero,
        color: isOnline ? AppColors.successBg : null,
        child: SwitchListTile(
          title: Text(isOnline ? 'متاح لاستلام الطلبات' : 'غير متاح', style: AppTypography.titleMedium),
          value: isOnline,
          onChanged: (v) => tryAction(context, () => sl<OrderRepository>().setOnline(uid, v)),
        ),
      );
}

class _History extends StatelessWidget {
  const _History({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) => PageWidth(
        child: PagedList<Order>(
          pager: () => sl<OrderRepository>().driverHistory(uid),
          empty: const MessageView(icon: Icons.history_rounded, title: 'لم توصّل طلبات بعد'),
          itemBuilder: (_, o) => Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoRow('طلب ${o.code}', money(o.total), strong: true),
                Text(o.liveStores.map((s) => s.name).join('، '), style: AppTypography.bodyMedium),
                InfoRow(o.area, 'التوصيل ${money(o.deliveryFee)}'),
                Text(dateTime(o.times['delivered'] ?? o.createdAt), style: AppTypography.caption),
              ],
            ),
          ),
        ),
      );
}
