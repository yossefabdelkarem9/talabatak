import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/order.dart';
import '../widgets/common.dart';

Color orderColor(OrderStatus s) => switch (s) {
      OrderStatus.received => AppColors.warning,
      OrderStatus.delivered => AppColors.success,
      OrderStatus.cancelled || OrderStatus.rejected => AppColors.error,
      _ => AppColors.electricBlueLight,
    };

Color storeColor(StoreStatus s) => switch (s) {
      StoreStatus.received => AppColors.warning,
      StoreStatus.ready || StoreStatus.pickedUp => AppColors.success,
      StoreStatus.preparing => AppColors.electricBlueLight,
      StoreStatus.rejected || StoreStatus.cancelled => AppColors.error,
    };

class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill(this.status, {super.key});
  final OrderStatus status;
  @override
  Widget build(BuildContext context) => Pill(status.label, color: orderColor(status));
}

class StoreStatusPill extends StatelessWidget {
  const StoreStatusPill(this.status, {super.key});
  final StoreStatus status;
  @override
  Widget build(BuildContext context) => Pill(status.label, color: storeColor(status));
}

class ItemRows extends StatelessWidget {
  const ItemRows(this.items, {super.key, this.showPrices = true});

  final List<OrderItem> items;
  final bool showPrices;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final i in items) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i.quantity}×',
                    style: AppTypography.titleSmall.copyWith(color: AppColors.orangeAccent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(i.name, style: AppTypography.bodyMedium)),
                  if (showPrices) Text(money(i.total), style: AppTypography.bodyMedium),
                ],
              ),
            ),
            if (i.notes.isNotEmpty)
              Text('ملاحظة: ${i.notes}', style: AppTypography.bodySmall.copyWith(color: AppColors.warning)),
          ],
        ],
      );
}

class OrderTotals extends StatelessWidget {
  const OrderTotals(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          InfoRow('الأصناف', money(order.subtotal)),
          InfoRow('التوصيل من ${storesCount(order.liveStores.isEmpty ? order.stores.length : order.liveStores.length)}',
              money(order.deliveryFee)),
          const Divider(),
          InfoRow('الإجمالي نقدًا', money(order.total), strong: true),
        ],
      );
}

/// One store's part of an order, with its own status.
class OrderStorePanel extends StatelessWidget {
  const OrderStorePanel(this.store, {super.key, this.footer});

  final OrderStore store;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(store.name, style: AppTypography.titleLarge)),
                const SizedBox(width: 8),
                Flexible(child: StoreStatusPill(store.status)),
              ],
            ),
            if (store.rejection.isNotEmpty)
              Text('السبب: ${store.rejection}', style: AppTypography.bodySmall.copyWith(color: AppColors.error)),
            const SizedBox(height: 6),
            ItemRows(store.items),
            ?footer,
          ],
        ),
      );
}
