import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/order.dart';
import '../widgets/common.dart';
import '../widgets/minute_builder.dart';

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
              Text('${i.quantity}×', style: AppTypography.titleSmall.copyWith(color: AppColors.orangeAccent)),
              const SizedBox(width: 8),
              Expanded(child: Text(i.name, style: AppTypography.bodyMedium)),
              if (showPrices) Text(money(i.total), style: AppTypography.bodyMedium),
            ],
          ),
        ),
        if (i.replaces.isNotEmpty)
          Text(
            'بديل عن ${i.replaces}',
            style: AppTypography.bodySmall.copyWith(color: AppColors.orangeAccent),
          ),
        if (i.options.isNotEmpty)
          Text(
            i.options.join('، '),
            style: AppTypography.bodySmall.copyWith(color: AppColors.electricBlueLight),
          ),
        if (i.notes.isNotEmpty)
          Text('ملاحظة: ${i.notes}', style: AppTypography.bodySmall.copyWith(color: AppColors.warning)),
      ],
    ],
  );
}

/// What the store wants to change, line by line.
class ChangeRows extends StatelessWidget {
  const ChangeRows(this.change, {super.key});

  final OrderChange change;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final c in change.changes)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                switch (c.action) {
                  'remove' => Icons.remove_circle_outline_rounded,
                  'replace' => Icons.swap_horiz_rounded,
                  _ => Icons.exposure_minus_1_rounded,
                },
                size: 20,
                color: AppColors.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(switch (c) {
                  ItemChange(action: 'remove') => '«${c.name}» غير متوفر وسيُحذف',
                  ItemChange(:final OrderItem item) =>
                    '«${c.name}» غير متوفر، البديل: ${item.quantity}× ${item.name}'
                        '${item.options.isEmpty ? '' : ' (${item.options.join('، ')})'} بـ ${money(item.total)}',
                  _ => '«${c.name}»: المتوفر ${c.quantity} فقط بدلًا من ${c.was}',
                }, style: AppTypography.bodyMedium),
              ),
            ],
          ),
        ),
      if (change.note.isNotEmpty) Text('رسالة المتجر: ${change.note}', style: AppTypography.bodySmall),
    ],
  );
}

/// "ready at 7:40", or how late the store is.
class ReadyAt extends StatelessWidget {
  const ReadyAt(this.at, {super.key});

  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final at = this.at;
    if (at == null) return const SizedBox.shrink();
    return MinuteBuilder(
      builder: (_, now) {
        final left = (at.difference(now).inSeconds / 60).ceil();
        return Row(
          children: [
            Icon(
              Icons.timer_outlined,
              size: 18,
              color: left < 0 ? AppColors.warning : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              left > 0 ? 'يجهز ${time(at)} (بعد $left دقيقة)' : 'كان متوقعًا ${time(at)}',
              style: AppTypography.bodySmall.copyWith(color: left < 0 ? AppColors.warning : null),
            ),
          ],
        );
      },
    );
  }
}

class OrderTotals extends StatelessWidget {
  const OrderTotals(this.order, {super.key});

  final Order order;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      InfoRow('الأصناف', money(order.subtotal)),
      InfoRow(
        'التوصيل من ${storesCount(order.liveStores.isEmpty ? order.stores.length : order.liveStores.length)}',
        money(order.deliveryFee),
      ),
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
        TitleRow(store.name, StoreStatusPill(store.status)),
        if (store.rejection.isNotEmpty)
          Text('السبب: ${store.rejection}', style: AppTypography.bodySmall.copyWith(color: AppColors.error)),
        if (store.status == StoreStatus.preparing) ReadyAt(store.readyAt),
        if (store.change != null)
          Text(
            'تعديل ينتظر موافقة العميل',
            style: AppTypography.bodySmall.copyWith(color: AppColors.warning),
          ),
        const SizedBox(height: 6),
        ItemRows(store.items),
        ?footer,
      ],
    ),
  );
}
