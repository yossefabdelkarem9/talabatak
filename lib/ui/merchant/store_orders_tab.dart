import 'package:flutter/material.dart';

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
import '../widgets/feedback.dart';
import '../widgets/minute_builder.dart';

class StoreOrdersTab extends StatefulWidget {
  const StoreOrdersTab({super.key, required this.storeId});

  final String storeId;

  @override
  State<StoreOrdersTab> createState() => _StoreOrdersTabState();
}

class _StoreOrdersTabState extends State<StoreOrdersTab> {
  bool _history = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('الحالية')),
              ButtonSegment(value: true, label: Text('السابقة')),
            ],
            selected: {_history},
            onSelectionChanged: (s) => setState(() => _history = s.first),
          ),
        ),
        Expanded(child: PageWidth(child: _history ? _past() : _current())),
      ],
    );
  }

  Widget _current() => StreamView<List<StoreOrder>>(
    id: widget.storeId,
    stream: () => sl<OrderRepository>().watchStoreActive(widget.storeId),
    builder: (_, orders) {
      // Orders waiting for an answer come first, oldest on top.
      int rank(StoreOrder o) => o.status.index;
      final list = [...orders.reversed]..sort((a, b) => rank(a).compareTo(rank(b)));
      return NewItemsAlert(
        ids: {
          for (final o in orders)
            if (o.status == StoreStatus.received) o.orderId,
        },
        message: 'طلب جديد بانتظار موافقتك',
        child: list.isEmpty
            ? const MessageView(
                icon: Icons.inbox_rounded,
                title: 'لا توجد طلبات حالية',
                message: 'الطلبات الجديدة تظهر هنا فورًا',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, i) => _StoreOrderCard(list[i], key: ValueKey(list[i].orderId)),
              ),
      );
    },
  );

  Widget _past() => PagedList<StoreOrder>(
    pager: () => sl<OrderRepository>().storeHistory(widget.storeId),
    empty: const MessageView(icon: Icons.history_rounded, title: 'لا توجد طلبات سابقة'),
    itemBuilder: (_, o) => _StoreOrderCard(o),
  );
}

class _StoreOrderCard extends StatelessWidget {
  const _StoreOrderCard(this.order, {super.key});

  final StoreOrder order;

  static const _reasons = ['الصنف غير متوفر', 'المتجر مزدحم', 'المتجر سيغلق الآن'];

  @override
  Widget build(BuildContext context) {
    final orders = sl<OrderRepository>();
    final o = order;

    Future<void> reject() async {
      final reason = await askText(
        context,
        title: 'الاعتذار عن الطلب',
        label: 'السبب (يظهر للعميل)',
        action: 'اعتذار',
        suggestions: _reasons,
      );
      if (reason != null) await orders.storeAction(o.orderId, MerchantAction.reject, reason: reason);
    }

    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TitleRow(
            'طلب ${o.code}',
            o.delivered ? const Pill('وصل للعميل', color: AppColors.success) : StoreStatusPill(o.status),
            style: AppTypography.headlineSmall,
          ),
          Text('${o.customerName} • ${dateTime(o.createdAt)}', style: AppTypography.bodySmall),
          if (o.status == StoreStatus.received)
            MinuteBuilder(
              builder: (_, now) {
                final waiting = now.difference(o.createdAt ?? now).inMinutes;
                return waiting < 5
                    ? const SizedBox.shrink()
                    : Text(
                        'العميل ينتظر ردك منذ $waiting دقيقة',
                        style: AppTypography.titleSmall.copyWith(color: AppColors.error),
                      );
              },
            ),
          const Divider(height: 20),
          ItemRows(o.items),
          if (o.note.isNotEmpty)
            Text(
              'ملاحظة العميل: ${o.note}',
              style: AppTypography.bodyMedium.copyWith(color: AppColors.warning),
            ),
          const Divider(height: 20),
          InfoRow('قيمة الأصناف', money(o.subtotal), strong: true),
          if (o.driverName.isNotEmpty) InfoRow('السائق', o.driverName),
          if (o.status == StoreStatus.received) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: 'قبول وبدء التجهيز',
                    onPressed: () => orders.storeAction(o.orderId, MerchantAction.accept),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppButton(label: 'اعتذار', kind: ButtonKind.danger, onPressed: reject),
                ),
              ],
            ),
          ],
          if (o.status == StoreStatus.preparing) ...[
            const SizedBox(height: 12),
            AppButton(
              label: 'الطلب جاهز للاستلام',
              icon: Icons.check_rounded,
              onPressed: () => orders.storeAction(o.orderId, MerchantAction.ready),
            ),
            Align(
              child: TextButton(
                onPressed: () => tryAction(context, reject),
                child: const Text('تعذّر التجهيز؟ اعتذر عن الطلب', style: TextStyle(color: AppColors.error)),
              ),
            ),
          ],
          if (o.status == StoreStatus.ready)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                o.driverName.isEmpty ? 'بانتظار سائق يستلم الطلب' : 'سلّم الطلب للسائق ${o.driverName}',
                style: AppTypography.bodyMedium.copyWith(color: AppColors.success),
              ),
            ),
        ],
      ),
    );
  }
}
