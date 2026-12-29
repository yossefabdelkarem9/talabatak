import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/live_location.dart';
import '../../data/order_repository.dart';
import '../../models/order.dart';
import '../../state/cart.dart';
import '../../state/session.dart';
import '../router.dart';
import '../shared/order_widgets.dart';
import '../shared/support_panel.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import '../widgets/maps.dart';
import 'cart_screen.dart';
import 'widgets/rate_order.dart';

/// Live tracking of one order, for the customer who made it.
class OrderScreen extends StatelessWidget {
  const OrderScreen({super.key, required this.orderId});

  final String orderId;

  Future<void> _orderAgain(BuildContext context, Order order) async {
    final cart = context.read<Cart>();
    final problems = await cart.addAgain(order);
    if (!context.mounted) return;
    if (problems.isNotEmpty) await showCartChanges(context, problems);
    if (context.mounted && !cart.isEmpty) await context.push(Routes.cart);
  }

  @override
  Widget build(BuildContext context) {
    final orders = sl<OrderRepository>();
    final uid = context.read<Session>().uid;
    return Scaffold(
      appBar: AppBar(title: const Text('متابعة الطلب')),
      body: StreamView<Order?>(
        id: orderId,
        stream: () => orders.watch(orderId),
        builder: (context, order) {
          if (order == null || order.userId != uid) {
            return const MessageView(icon: Icons.receipt_long_rounded, title: 'الطلب غير موجود');
          }
          return PageWidth(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final s in order.waitingForCustomer)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: _ChangeRequest(order, s)),
                _Status(order),
                if (order.isTracked) ...[const SizedBox(height: 12), _LiveMap(order)],
                if (order.active && order.driverId != null) ...[
                  const SizedBox(height: 12),
                  Panel(
                    child: ContactRow(
                      icon: Icons.delivery_dining_rounded,
                      name: order.driverName,
                      phone: order.driverPhone,
                      subtitle: 'سائق التوصيل',
                    ),
                  ),
                ],
                if (order.canRate) ...[const SizedBox(height: 12), RateOrderPanel(order)],
                const SectionTitle('المتاجر'),
                for (final s in order.stores)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: OrderStorePanel(s)),
                if (order.note.isNotEmpty) Panel(child: InfoRow('ملاحظتك', order.note)),
                const SizedBox(height: 12),
                Panel(child: OrderTotals(order)),
                if (!order.active) ...[
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'اطلب مرة أخرى',
                    icon: Icons.replay_rounded,
                    onPressed: () => _orderAgain(context, order),
                  ),
                ],
                const SupportPanel(),
                if (order.canCancel) ...[
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'إلغاء الطلب',
                    kind: ButtonKind.danger,
                    onPressed: () async {
                      final yes = await confirm(
                        context,
                        title: 'إلغاء الطلب؟',
                        action: 'إلغاء الطلب',
                        danger: true,
                      );
                      if (yes) await orders.cancel(orderId);
                    },
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The store lacks something: the customer accepts the change or leaves it.
class _ChangeRequest extends StatelessWidget {
  const _ChangeRequest(this.order, this.store);

  final Order order;
  final OrderStore store;

  Future<void> _answer(bool accept) =>
      sl<OrderRepository>().answerChange(order.id, store.id, store.change!.id, accept: accept);

  @override
  Widget build(BuildContext context) {
    final change = store.change!;
    final alone = order.liveStores.length == 1;
    return Panel(
      color: AppColors.warningBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${store.name} يحتاج موافقتك على تعديل',
            style: AppTypography.titleLarge.copyWith(color: AppColors.warning),
          ),
          const SizedBox(height: 8),
          ChangeRows(change),
          const Divider(height: 20),
          InfoRow('أصناف المتجر قبل التعديل', money(store.subtotal)),
          InfoRow('بعد التعديل', money(change.subtotal), strong: true),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: AppButton(label: 'موافق على التعديل', onPressed: () => _answer(true)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'رفض',
                  kind: ButtonKind.danger,
                  onPressed: () async {
                    final yes = await confirm(
                      context,
                      title: 'رفض التعديل؟',
                      message: alone
                          ? 'سيُلغى الطلب بالكامل.'
                          : 'سيُلغى طلبك من ${store.name} فقط، وتكمل باقي المتاجر.',
                      action: 'رفض التعديل',
                      danger: true,
                    );
                    if (yes) await _answer(false);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.order);

  final Order order;

  static const _steps = [
    (OrderStatus.received, 'استلمنا طلبك'),
    (OrderStatus.preparing, 'المتاجر تجهّز طلبك'),
    (OrderStatus.ready, 'كل الأصناف جاهزة'),
    (OrderStatus.onTheWay, 'السائق في الطريق إليك'),
    (OrderStatus.arrived, 'السائق وصل'),
    (OrderStatus.delivered, 'تم التسليم'),
  ];

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('طلب ${order.code}', style: AppTypography.bodyMedium)),
              Text(dateTime(order.createdAt), style: AppTypography.bodySmall),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            order.status.label,
            style: AppTypography.headlineLarge.copyWith(color: orderColor(order.status)),
          ),
          if (order.cancelReason.isNotEmpty)
            Text('السبب: ${order.cancelReason}', style: AppTypography.bodyMedium),
          if (!order.status.isFailed) ...[
            const SizedBox(height: 12),
            for (final (status, label) in _steps) _step(status, label),
          ],
        ],
      ),
    );
  }

  Widget _step(OrderStatus step, String label) {
    final done = order.status.index >= step.index;
    final at = order.times[step.name];
    final color = done ? AppColors.success : AppColors.textTertiary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMedium.copyWith(color: done ? null : AppColors.textTertiary),
            ),
          ),
          if (done && at != null) Text(time(at), style: AppTypography.bodySmall),
        ],
      ),
    );
  }
}

class _LiveMap extends StatelessWidget {
  const _LiveMap(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) {
    return StreamView<OrderContact?>(
      id: order.id,
      stream: () => sl<OrderRepository>().watchContact(order.id),
      builder: (_, contact) => StreamView<DriverPosition?>(
        id: order.id,
        stream: () => sl<LiveLocation>().watch(order.id),
        builder: (_, driver) {
          final home = contact == null ? null : LatLng(contact.latitude, contact.longitude);
          final car = driver == null ? null : LatLng(driver.latitude, driver.longitude);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RouteMap(
                key: const Key('live-map'),
                height: 280,
                points: [
                  if (home != null)
                    MapPoint(home, Icons.home_rounded, color: AppColors.success, label: 'عنوانك'),
                  if (car != null)
                    MapPoint(
                      car,
                      Icons.delivery_dining_rounded,
                      color: AppColors.orangeAccentDark,
                      label: 'السائق',
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                driver == null
                    ? 'بانتظار إشارة موقع السائق…'
                    : '${home == null ? '' : 'السائق على بعد ${distance(metresBetween(home, car!))} تقريبًا • '}'
                          'آخر تحديث ${time(driver.at)}',
                style: AppTypography.bodySmall,
              ),
            ],
          );
        },
      ),
    );
  }
}
