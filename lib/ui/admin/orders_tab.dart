import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/admin_repository.dart';
import '../../data/order_repository.dart';
import '../../models/admin.dart';
import '../../models/order.dart';
import '../shared/new_items_alert.dart';
import '../shared/order_widgets.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import '../widgets/maps.dart';
import '../widgets/minute_builder.dart';

class AdminOrdersTab extends StatefulWidget {
  const AdminOrdersTab({super.key});

  @override
  State<AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends State<AdminOrdersTab> {
  bool _finished = false;

  @override
  Widget build(BuildContext context) {
    final orders = sl<OrderRepository>();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('الجارية')),
              ButtonSegment(value: true, label: Text('المنتهية')),
            ],
            selected: {_finished},
            onSelectionChanged: (s) => setState(() => _finished = s.first),
          ),
        ),
        if (!_finished) const _Problems(),
        Expanded(
          child: PageWidth(
            child: _finished
                ? PagedList<Order>(
                    pager: orders.finished,
                    empty: const MessageView(icon: Icons.history_rounded, title: 'لا توجد طلبات منتهية'),
                    itemBuilder: (_, o) => _OrderCard(o),
                  )
                : StreamView<List<Order>>(
                    stream: orders.watchAllActive,
                    builder: (_, list) => list.isEmpty
                        ? const MessageView(icon: Icons.inbox_rounded, title: 'لا توجد طلبات جارية')
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: list.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 12),
                            itemBuilder: (_, i) => _OrderCard(list[i]),
                          ),
                  ),
          ),
        ),
      ],
    );
  }
}

/// What stores and drivers reported and nobody closed yet.
class _Problems extends StatelessWidget {
  const _Problems();

  @override
  Widget build(BuildContext context) {
    final orders = sl<OrderRepository>();
    return StreamView<List<Problem>>(
      stream: orders.watchProblems,
      loading: const SizedBox.shrink(),
      builder: (context, problems) => NewItemsAlert(
        ids: {for (final p in problems) p.id},
        message: 'بلاغ جديد عن مشكلة في طلب',
        child: problems.isEmpty
            ? const SizedBox.shrink()
            : ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: PageWidth(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    children: [for (final p in problems) _row(context, p)],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _row(BuildContext context, Problem p) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Panel(
      color: AppColors.errorBg,
      padding: const EdgeInsets.all(12),
      onTap: () => Navigator.of(
        context,
      ).push<void>(MaterialPageRoute(builder: (_) => AdminOrderScreen(orderId: p.orderId))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ContactRow(
            icon: Icons.report_problem_rounded,
            name: p.text,
            phone: p.phone,
            subtitle: '${p.name} • طلب ${p.code} • ${time(p.createdAt)}',
          ),
          TextButton(
            onPressed: () => tryAction(context, () => sl<OrderRepository>().resolveProblem(p.id)),
            child: const Text('تم الحل'),
          ),
        ],
      ),
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard(this.order);

  final Order order;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: () => Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => AdminOrderScreen(orderId: order.id))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitleRow('طلب ${order.code}', OrderStatusPill(order.status)),
        Text(
          '${order.customerName} • ${order.stores.map((s) => s.name).join('، ')}',
          style: AppTypography.bodyMedium,
        ),
        if (order.active)
          MinuteBuilder(
            builder: (_, now) {
              final delay = order.delayAt(now);
              return delay == null
                  ? const SizedBox.shrink()
                  : Text('⚠ $delay', style: AppTypography.titleSmall.copyWith(color: AppColors.error));
            },
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                '${dateTime(order.createdAt)} • ${order.driverId == null ? 'بدون سائق' : order.driverName}',
                style: AppTypography.bodySmall,
              ),
            ),
            Text(money(order.total), style: AppTypography.titleMedium),
          ],
        ),
      ],
    ),
  );
}

class AdminOrderScreen extends StatelessWidget {
  const AdminOrderScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context) {
    final orders = sl<OrderRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الطلب')),
      body: StreamView<Order?>(
        stream: () => orders.watch(orderId),
        builder: (context, order) {
          if (order == null) {
            return const MessageView(icon: Icons.receipt_long_rounded, title: 'الطلب غير موجود');
          }
          final untouched = order.stores.every((s) => s.status != StoreStatus.pickedUp);
          return PageWidth(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InfoRow(
                        'طلب ${order.code}',
                        order.status.label,
                        strong: true,
                        color: orderColor(order.status),
                      ),
                      InfoRow('وقت الطلب', dateTime(order.createdAt)),
                      if (order.cancelReason.isNotEmpty) InfoRow('سبب الإلغاء', order.cancelReason),
                      if (order.note.isNotEmpty) InfoRow('ملاحظة العميل', order.note),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                StreamView<OrderContact?>(
                  stream: () => orders.watchContact(orderId),
                  loading: const SizedBox.shrink(),
                  builder: (_, c) => c == null
                      ? const SizedBox.shrink()
                      : Panel(
                          child: ContactRow(
                            icon: Icons.person_rounded,
                            name: c.name,
                            phone: c.phone,
                            subtitle: c.address,
                          ),
                        ),
                ),
                if (order.driverId != null) ...[
                  const SizedBox(height: 12),
                  Panel(
                    child: ContactRow(
                      icon: Icons.delivery_dining_rounded,
                      name: order.driverName,
                      phone: order.driverPhone,
                    ),
                  ),
                ],
                const SectionTitle('المتاجر'),
                for (final s in order.stores)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: OrderStorePanel(s, footer: s.change == null ? null : ChangeRows(s.change!)),
                  ),
                Panel(child: OrderTotals(order)),
                if (order.active) ...[
                  const SizedBox(height: 16),
                  if (order.openToDrivers)
                    AppButton(
                      label: 'إسناد لسائق',
                      icon: Icons.person_add_alt_1_rounded,
                      onPressed: () async {
                        final driver = await _pickDriver(context);
                        if (driver != null) await orders.adminAssign(orderId, driver.id);
                      },
                    ),
                  if (order.driverId != null && untouched)
                    AppButton(
                      label: 'سحب الطلب من السائق',
                      kind: ButtonKind.outline,
                      onPressed: () async {
                        if (await confirm(
                          context,
                          title: 'سحب الطلب من ${order.driverName}؟',
                          action: 'سحب',
                        )) {
                          await orders.adminUnassign(orderId);
                        }
                      },
                    ),
                  const SizedBox(height: 12),
                  AppButton(
                    label: 'إلغاء الطلب',
                    kind: ButtonKind.danger,
                    onPressed: () async {
                      final reason = await askText(
                        context,
                        title: 'إلغاء الطلب',
                        label: 'السبب (يظهر للعميل)',
                        action: 'إلغاء الطلب',
                      );
                      if (reason != null) await orders.adminCancel(orderId, reason);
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

  Future<DriverInfo?> _pickDriver(BuildContext context) => showModalBottomSheet<DriverInfo>(
    context: context,
    showDragHandle: true,
    builder: (_) => StreamView<List<DriverInfo>>(
      stream: sl<AdminRepository>().watchDrivers,
      builder: (context, all) {
        final free = all.where((d) => d.isActive && d.activeOrderId == null).toList()
          ..sort((a, b) => (b.isOnline ? 1 : 0) - (a.isOnline ? 1 : 0));
        if (free.isEmpty) {
          return const MessageView(icon: Icons.person_off_rounded, title: 'لا يوجد سائق متفرغ');
        }
        return ListView(
          children: [
            for (final d in free)
              ListTile(
                leading: Icon(
                  Icons.circle,
                  size: 14,
                  color: d.isOnline ? AppColors.success : AppColors.textTertiary,
                ),
                title: Text(d.name),
                subtitle: Text(d.isOnline ? 'متاح الآن' : 'غير متاح'),
                onTap: () => Navigator.pop(context, d),
              ),
          ],
        );
      },
    ),
  );
}
