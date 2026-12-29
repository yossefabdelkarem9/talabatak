import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/order_repository.dart';
import '../../models/order.dart';
import '../router.dart';
import '../shared/order_widgets.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key, required this.uid});

  final String uid;

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  static const _page = 30;
  int _limit = _page;

  @override
  Widget build(BuildContext context) {
    return StreamView<List<Order>>(
      id: _limit,
      stream: () => sl<OrderRepository>().watchMine(widget.uid, limit: _limit),
      builder: (context, orders) {
        if (orders.isEmpty) {
          return const MessageView(
            icon: Icons.receipt_long_rounded,
            title: 'لا توجد طلبات بعد',
            message: 'أول طلب لك سيظهر هنا',
          );
        }
        return PageWidth(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              if (i < orders.length) return _OrderCard(orders[i]);
              if (orders.length < _limit) return const SizedBox.shrink();
              return TextButton(
                onPressed: () => setState(() => _limit += _page),
                child: const Text('عرض طلبات أقدم'),
              );
            },
          ),
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    return Panel(
      onTap: () => context.push(Routes.order(order.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleRow('طلب ${order.code}', OrderStatusPill(order.status)),
          if (order.waitingForCustomer.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Pill('يحتاج ردك على تعديل', color: AppColors.warning),
            ),
          const SizedBox(height: 4),
          Text(order.stores.map((s) => s.name).join('، '), style: AppTypography.bodyMedium),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(child: Text(dateTime(order.createdAt), style: AppTypography.bodySmall)),
              Text(money(order.total), style: AppTypography.titleMedium),
            ],
          ),
        ],
      ),
    );
  }
}
