import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/order_repository.dart';
import '../../models/order.dart';
import '../../state/driver_tracker.dart';
import '../shared/order_widgets.dart';
import '../shared/report_problem.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import '../widgets/maps.dart';
import 'offers_view.dart';

/// The order the driver is working on: where to go, in which order, whom to
/// call, how much to collect, and one button for the next step.
class TripView extends StatelessWidget {
  const TripView({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    final orders = sl<OrderRepository>();
    return StreamView<Order?>(
      stream: () => orders.watch(orderId),
      builder: (_, order) {
        if (order == null) {
          return const MessageView(icon: Icons.receipt_long_rounded, title: 'الطلب غير موجود');
        }
        return StreamView<OrderContact?>(
          stream: () => orders.watchContact(orderId),
          builder: (_, contact) => _Trip(order: order, contact: contact),
        );
      },
    );
  }
}

class _Trip extends StatefulWidget {
  const _Trip({required this.order, required this.contact});

  final Order order;
  final OrderContact? contact;

  @override
  State<_Trip> createState() => _TripState();
}

class _TripState extends State<_Trip> {
  final _tracker = sl<DriverTracker>();
  final _orders = sl<OrderRepository>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _track());
  }

  @override
  void didUpdateWidget(_Trip old) {
    super.didUpdateWidget(old);
    if (old.order.isTracked != widget.order.isTracked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _track());
    }
  }

  /// Position is shared only between the last pickup and the delivery.
  void _track() => _tracker.follow(widget.order.isTracked ? widget.order.id : null);

  @override
  void dispose() {
    // The trip ended or the driver signed out.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tracker.follow(null));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final contact = widget.contact;
    final tracker = context.watch<DriverTracker>();
    final home = contact == null
        ? LatLng(order.dropoffLat, order.dropoffLng)
        : LatLng(contact.latitude, contact.longitude);
    final live = order.liveStores;
    final me = tracker.position;
    final here = me == null ? null : LatLng(me.latitude, me.longitude);

    // Ready stores first, each time the nearest one; then the customer.
    final waiting = live.where((s) => s.status != StoreStatus.pickedUp).toList();
    final start = here ?? (waiting.isEmpty ? home : storePoint(waiting.first));
    final next = [
      ...nearestFirst(start, waiting.where((s) => s.status == StoreStatus.ready).toList(), storePoint),
      ...nearestFirst(start, waiting.where((s) => s.status != StoreStatus.ready).toList(), storePoint),
    ];
    final stops = [...next.map(storePoint), home];

    return PageWidth(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TitleRow('طلب ${order.code}', _StepPill(order), style: AppTypography.headlineLarge),
          const SizedBox(height: 12),
          RouteMap(
            height: 260,
            route: [?here, ...stops],
            points: [
              for (final (i, s) in next.indexed)
                MapPoint(storePoint(s), Icons.storefront_rounded, label: '${i + 1}. ${s.name}'),
              MapPoint(home, Icons.home_rounded, color: AppColors.success, label: 'العميل'),
              if (here != null)
                MapPoint(here, Icons.navigation_rounded, color: AppColors.orangeAccentDark, label: 'أنت'),
            ],
          ),
          const SizedBox(height: 10),
          AppButton(
            label: 'ابدأ الملاحة في خرائط جوجل',
            icon: Icons.navigation_rounded,
            kind: ButtonKind.outline,
            onPressed: () => openNavigation(context, stops),
          ),
          if (order.isTracked) _TrackerNote(tracker),
          if (next.isNotEmpty) const SectionTitle('استلم من المتاجر بهذا الترتيب'),
          for (final (i, s) in next.indexed)
            Padding(padding: const EdgeInsets.only(bottom: 12), child: _pickup(i + 1, s)),
          const SectionTitle('التسليم للعميل'),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ContactRow(icon: Icons.person_rounded, name: order.customerName, phone: contact?.phone ?? ''),
                const Divider(height: 20),
                Text(contact?.address ?? order.area, style: AppTypography.bodyLarge),
                if (contact != null && contact.instructions.isNotEmpty)
                  Text('تعليمات: ${contact.instructions}', style: AppTypography.bodyMedium),
                if (order.note.isNotEmpty) Text('ملاحظة: ${order.note}', style: AppTypography.bodyMedium),
                const Divider(height: 20),
                InfoRow(
                  'المطلوب تحصيله نقدًا',
                  money(order.total),
                  strong: true,
                  color: AppColors.orangeAccent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ..._actions(),
          ReportProblemButton(
            orderId: order.id,
            suggestions: const ['العميل لا يرد', 'العنوان غير واضح', 'المتجر متأخر', 'عطل في المركبة'],
          ),
          if (order.stores.any((s) => s.status == StoreStatus.pickedUp)) ...[
            const SectionTitle('تم استلامه'),
            for (final s in order.stores.where((s) => s.status == StoreStatus.pickedUp))
              Padding(padding: const EdgeInsets.only(bottom: 12), child: OrderStorePanel(s)),
          ],
        ],
      ),
    );
  }

  Widget _pickup(int number, OrderStore s) => OrderStorePanel(
    s,
    footer: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 20),
        ContactRow(icon: Icons.location_on_rounded, name: '$number. ${s.address}', phone: s.phone),
        const SizedBox(height: 8),
        AppButton(
          label: s.status == StoreStatus.ready ? 'استلمت الطلب من المتجر' : 'المتجر ما زال يجهّز الطلب',
          icon: Icons.inventory_2_rounded,
          onPressed: s.status == StoreStatus.ready ? () => _orders.pickUp(widget.order.id, s.id) : null,
        ),
      ],
    ),
  );

  List<Widget> _actions() {
    final order = widget.order;
    final untouched = order.stores.every((s) => s.status != StoreStatus.pickedUp);
    return [
      if (order.status == OrderStatus.onTheWay)
        AppButton(
          label: 'وصلت للعميل',
          icon: Icons.pin_drop_rounded,
          onPressed: () => _orders.arrived(order.id),
        ),
      if (order.status == OrderStatus.arrived)
        AppButton(
          label: 'سلّمت الطلب واستلمت ${money(order.total)}',
          kind: ButtonKind.secondary,
          icon: Icons.check_circle_rounded,
          onPressed: () async {
            final yes = await confirm(
              context,
              title: 'تأكيد التسليم',
              message: 'هل سلّمت كل الأصناف واستلمت ${money(order.total)} نقدًا؟',
              action: 'نعم، تم',
            );
            if (yes) await _orders.complete(order.id);
          },
        ),
      if (untouched)
        AppButton(
          label: 'الاعتذار عن الطلب',
          kind: ButtonKind.danger,
          onPressed: () async {
            final yes = await confirm(
              context,
              title: 'الاعتذار عن الطلب؟',
              message: 'سيعود الطلب لباقي السائقين.',
              action: 'اعتذار',
              danger: true,
            );
            if (yes) await _orders.release(order.id);
          },
        ),
    ];
  }
}

/// The same statuses in the driver's words.
class _StepPill extends StatelessWidget {
  const _StepPill(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) => Pill(switch (order.status) {
    OrderStatus.onTheWay => 'في الطريق للعميل',
    OrderStatus.arrived => 'وصلت للعميل',
    OrderStatus.ready => 'جاهز للاستلام',
    _ => 'المتاجر تجهّز',
  }, color: orderColor(order.status));
}

class _TrackerNote extends StatelessWidget {
  const _TrackerNote(this.tracker);

  final DriverTracker tracker;

  @override
  Widget build(BuildContext context) {
    final (text, color) = switch (tracker.state) {
      TrackerState.sharing => ('موقعك ظاهر للعميل حتى التسليم فقط', AppColors.success),
      TrackerState.gpsOff => ('شغّل خدمة الموقع (GPS) ليرى العميل مكانك', AppColors.warning),
      TrackerState.noPermission => ('اسمح للتطبيق باستخدام الموقع ليرى العميل مكانك', AppColors.warning),
      TrackerState.weak => (
        'جهازك لا يعرف مكانك بدقة، فلن يظهر للعميل. استخدم موبايل به GPS',
        AppColors.warning,
      ),
      _ => ('جاري تحديد موقعك…', AppColors.textSecondary),
    };
    final needsHelp = tracker.state == TrackerState.gpsOff || tracker.state == TrackerState.noPermission;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.share_location_rounded, size: 20, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: AppTypography.bodySmall.copyWith(color: color)),
          ),
          if (needsHelp) TextButton(onPressed: tracker.start, child: const Text('إعادة المحاولة')),
        ],
      ),
    );
  }
}
