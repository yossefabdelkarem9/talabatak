import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_typography.dart';
import '../../data/admin_repository.dart';
import '../../models/admin.dart';
import '../shared/period_picker.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';

/// Totals of a period and everything the admins did.
class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key});

  @override
  Widget build(BuildContext context) {
    final admin = sl<AdminRepository>();
    return PageWidth(
      child: PagedList<AuditEntry>(
        pager: admin.audit,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PeriodPicker(
              builder: (_, period) => StreamView<DayStats>(
                id: period,
                stream: () => admin.watchStats(period.days),
                builder: (_, s) => Panel(
                  child: Column(
                    children: [
                      InfoRow('طلبات تم تسليمها', '${s.orders}'),
                      InfoRow('مبيعات المتاجر', money(s.sales)),
                      InfoRow('رسوم التوصيل', money(s.deliveryFees)),
                      InfoRow('نصيب التطبيق', money(s.platform), strong: true),
                    ],
                  ),
                ),
              ),
            ),
            const SectionTitle('سجل الإدارة'),
          ],
        ),
        empty: const MessageView(icon: Icons.fact_check_rounded, title: 'لا توجد عمليات بعد'),
        itemBuilder: (_, e) => Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${e.actorName} ${e.label}', style: AppTypography.titleSmall),
              if (_detail(e).isNotEmpty) Text(_detail(e), style: AppTypography.bodySmall),
              Text(dateTime(e.createdAt), style: AppTypography.caption),
            ],
          ),
        ),
      ),
    );
  }

  static String _detail(AuditEntry e) {
    final d = e.details;
    return [
      if (d['name'] is String) d['name'] as String,
      if (d['code'] is String) 'طلب ${d['code']}',
      if (d['amount'] is num) money(d['amount'] as num),
      if (d['reason'] is String) 'السبب: ${d['reason']}',
    ].join(' • ');
  }
}
