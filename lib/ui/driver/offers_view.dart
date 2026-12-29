import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/order_repository.dart';
import '../../models/order.dart';
import '../shared/new_items_alert.dart';
import '../shared/order_widgets.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/maps.dart';

LatLng storePoint(OrderStore s) => LatLng(s.latitude, s.longitude);

/// Orders whose stores all answered and that no driver took yet.
class OffersView extends StatelessWidget {
  const OffersView({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamView<List<Order>>(
      stream: sl<OrderRepository>().watchOffers,
      builder: (_, offers) => NewItemsAlert(
        ids: {for (final o in offers) o.id},
        message: 'طلب جديد متاح للتوصيل',
        child: offers.isEmpty
            ? const MessageView(
                icon: Icons.hourglass_empty_rounded,
                title: 'لا توجد طلبات الآن',
                message: 'ستظهر الطلبات الجديدة هنا تلقائيًا',
              )
            : PageWidth(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: offers.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _OfferCard(offers[i]),
                ),
              ),
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    final stores = order.liveStores;
    final home = LatLng(order.dropoffLat, order.dropoffLng);
    final trip = tripMetres([...stores.map(storePoint), home]);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  money(order.deliveryFee),
                  style: AppTypography.headlineLarge.copyWith(color: AppColors.success),
                ),
              ),
              OrderStatusPill(order.status),
            ],
          ),
          Text('رسوم التوصيل • طلب ${order.code}', style: AppTypography.bodySmall),
          const Divider(height: 20),
          for (final s in stores)
            _place(
              Icons.storefront_rounded,
              s.name,
              [
                s.address,
                if (s.status == StoreStatus.preparing && s.readyAt != null) 'يجهز ${time(s.readyAt)}',
              ].join(' • '),
              AppColors.electricBlueLight,
            ),
          _place(
            Icons.home_rounded,
            order.area.isEmpty ? 'عنوان العميل' : order.area,
            'العنوان الكامل بعد القبول',
            AppColors.success,
          ),
          const SizedBox(height: 8),
          Text(
            '${storesCount(stores.length)} • نحو ${distance(trip)} • تحصّل ${money(order.total)} نقدًا',
            style: AppTypography.bodySmall,
          ),
          const SizedBox(height: 12),
          AppButton(label: 'قبول الطلب', onPressed: () => sl<OrderRepository>().accept(order.id)),
        ],
      ),
    );
  }

  Widget _place(IconData icon, String title, String subtitle, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.titleSmall),
              if (subtitle.isNotEmpty) Text(subtitle, style: AppTypography.bodySmall),
            ],
          ),
        ),
      ],
    ),
  );
}
