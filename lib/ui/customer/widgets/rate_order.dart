import 'package:flutter/material.dart';

import '../../../core/di.dart';
import '../../../core/errors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/order_repository.dart';
import '../../../models/order.dart';
import '../../widgets/app_button.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import '../../widgets/stars.dart';

/// Shown on a delivered order until the customer rates it.
class RateOrderPanel extends StatefulWidget {
  const RateOrderPanel(this.order, {super.key});

  final Order order;

  @override
  State<RateOrderPanel> createState() => _RateOrderPanelState();
}

class _RateOrderPanelState extends State<RateOrderPanel> {
  final _comment = TextEditingController();
  final _stores = <String, int>{};
  int? _driver;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_stores.isEmpty && _driver == null) throw const AppException('اختر عدد النجوم أولًا.');
    await sl<OrderRepository>().rate(
      widget.order.id,
      stores: _stores,
      driver: _driver,
      comment: _comment.text.trim(),
    );
    if (mounted) showMessage(context, 'شكرًا لتقييمك');
  }

  Widget _row(String title, int? value, ValueChanged<int> onChanged) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTypography.titleSmall),
        Stars(value ?? 0, size: 30, onChanged: (v) => setState(() => onChanged(v))),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('قيّم طلبك', style: AppTypography.titleLarge),
          for (final s in order.stores.where((s) => s.status == StoreStatus.pickedUp))
            _row(s.name, _stores[s.id], (v) => _stores[s.id] = v),
          if (order.driverId != null) _row('السائق ${order.driverName}', _driver, (v) => _driver = v),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'تعليق (اختياري)',
              helperText: 'يظهر للمتجر والإدارة فقط',
            ),
          ),
          const SizedBox(height: 8),
          AppButton(label: 'إرسال التقييم', onPressed: _send),
        ],
      ),
    );
  }
}
