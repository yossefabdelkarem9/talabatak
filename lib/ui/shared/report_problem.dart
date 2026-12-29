import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../data/order_repository.dart';
import '../widgets/feedback.dart';

/// Lets a store or a driver call the admin for help with an order.
class ReportProblemButton extends StatelessWidget {
  const ReportProblemButton({super.key, required this.orderId, required this.suggestions});

  final String orderId;
  final List<String> suggestions;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      icon: const Icon(Icons.support_agent_rounded),
      label: const Text('بلّغ الإدارة بمشكلة'),
      onPressed: () => tryAction(context, () async {
        final text = await askText(
          context,
          title: 'مشكلة في الطلب',
          label: 'اكتب المشكلة',
          action: 'إرسال',
          maxLength: 200,
          suggestions: suggestions,
        );
        if (text == null) return;
        await sl<OrderRepository>().reportProblem(orderId, text);
        if (context.mounted) showMessage(context, 'وصل البلاغ للإدارة');
      }),
    ),
  );
}
