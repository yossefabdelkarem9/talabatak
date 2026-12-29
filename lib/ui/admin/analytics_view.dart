import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/account_repository.dart';
import '../../data/admin_repository.dart';
import '../../models/account.dart';
import '../../models/admin.dart';
import '../shared/period_picker.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';

/// Every number of a period, compared with the period before it.
class AnalyticsView extends StatelessWidget {
  const AnalyticsView({super.key});

  @override
  Widget build(BuildContext context) => PageWidth(
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _Cash(),
        const SectionTitle('الأداء'),
        PeriodPicker(
          builder: (_, period) => StreamView<Map<String, DayStats>>(
            id: period,
            stream: () => sl<AdminRepository>().watchStats(period.days * 2),
            builder: (_, days) => _Report(period.days, days),
          ),
        ),
      ],
    ),
  );
}

/// Where the money is right now, whatever the period.
class _Cash extends StatelessWidget {
  const _Cash();

  @override
  Widget build(BuildContext context) {
    final accounts = sl<AccountRepository>();
    return StreamView<List<Account>>(
      stream: () => accounts.watchAll('driver'),
      builder: (_, drivers) => StreamView<List<Account>>(
        stream: () => accounts.watchAll('merchant'),
        builder: (_, stores) {
          final all = [...drivers, ...stores];
          double sum(Iterable<Account> of, double Function(Account) value) =>
              roundMoney(of.fold(0.0, (total, a) => total + value(a)));
          final withDrivers = sum(drivers, (a) => a.balance < 0 ? -a.balance : 0);
          final toDrivers = sum(drivers, (a) => a.balance > 0 ? a.balance : 0);
          final toStores = sum(stores, (a) => a.balance);
          final inHand = sum(all, (a) => a.paidIn - a.paidOut);
          return Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('الفلوس فين دلوقتي', style: AppTypography.headlineSmall),
                const SizedBox(height: 8),
                InfoRow('نقدية في الخزنة (استلمتها − دفعتها)', money(inHand)),
                InfoRow('نقدية مع السائقين لم تُسلَّم', money(withDrivers), color: AppColors.orangeAccent),
                InfoRow('مستحق للمتاجر', money(toStores)),
                if (toDrivers > 0) InfoRow('مستحق للسائقين', money(toDrivers)),
                const Divider(height: 20),
                InfoRow(
                  'صافي التطبيق منذ البداية',
                  money(inHand + withDrivers - toStores - toDrivers),
                  strong: true,
                ),
                Text('الخزنة + ما مع السائقين − المستحق للمتاجر والسائقين', style: AppTypography.caption),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report(this.count, this.days);

  final int count;
  final Map<String, DayStats> days;

  DayStats _total(List<String> keys) =>
      keys.fold(const DayStats(), (sum, k) => sum + (days[k] ?? const DayStats()));

  @override
  Widget build(BuildContext context) {
    final keys = dayKeys(count);
    final s = _total(keys);
    final before = _total(dayKeys(count, back: count));
    const gap = SizedBox(height: 12);

    List<Bar> daily(double Function(DayStats) value) => [
      for (final k in keys) (label: shortDay(k), value: value(days[k] ?? const DayStats())),
    ];
    List<Ranking> ranking(Map<String, Tally> of) => [
      for (final t in ranked(of)) (name: t.name, value: t.amount, detail: '${t.count} طلب'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TileGrid([
          StatTile('طلبات جديدة', '${s.placed}', now: s.placed, before: before.placed),
          StatTile('تم تسليمها', '${s.orders}', now: s.orders, before: before.orders),
          StatTile(
            'لم تكتمل',
            '${s.failed} (${s.failedPercent}%)',
            now: s.failed,
            before: before.failed,
            lessIsBetter: true,
          ),
          StatTile('مبيعات المتاجر', money(s.sales), now: s.sales, before: before.sales),
          StatTile(
            'متوسط قيمة الطلب',
            money(s.averageOrder),
            now: s.averageOrder,
            before: before.averageOrder,
          ),
          StatTile(
            'متوسط زمن التوصيل',
            s.averageMinutes == 0 ? '—' : '${s.averageMinutes} دقيقة',
            now: s.averageMinutes,
            before: before.averageMinutes,
            lessIsBetter: true,
          ),
        ]),
        if (count > 1) ...[
          gap,
          BarChart(title: 'المبيعات يوميًا', bars: daily((d) => d.sales), format: money),
          gap,
          BarChart(
            title: 'الطلبات المسلّمة يوميًا',
            bars: daily((d) => d.orders.toDouble()),
            format: (v) => '${v.round()} طلب',
          ),
        ],
        gap,
        BarChart(title: 'الطلبات حسب الساعة', bars: hourBars(s.hours), format: (v) => '${v.round()} طلب'),
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('حساب الفترة', style: AppTypography.titleMedium),
              InfoRow('نقدية دفعها العملاء', money(s.collected)),
              InfoRow('منها رسوم التوصيل', money(s.deliveryFees)),
              InfoRow('صافي المتاجر', money(s.sales - s.commission)),
              InfoRow('أجر السائقين', money(s.driverPay)),
              const Divider(height: 20),
              InfoRow('عمولة التطبيق من المتاجر', money(s.commission)),
              InfoRow('نصيب التطبيق من التوصيل', money(s.platform - s.commission)),
              InfoRow('ربح التطبيق', money(s.platform), strong: true, color: AppColors.success),
              if (s.orders > 0 && s.platform == 0)
                Text(
                  'الربح صفر لأن العمولة 0% ونصيب السائق 100%. غيّرهما من الإعدادات.',
                  style: AppTypography.bodySmall.copyWith(color: AppColors.warning),
                ),
              const Divider(height: 20),
              InfoRow('استلمته الإدارة', money(s.paidIn)),
              InfoRow('دفعته الإدارة', money(s.paidOut)),
            ],
          ),
        ),
        gap,
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('طلبات لم تكتمل', style: AppTypography.titleMedium),
              InfoRow('ألغاها العميل', '${s.failedBy['customer'] ?? 0}'),
              InfoRow('اعتذرت عنها المتاجر', '${s.failedBy['store'] ?? 0}'),
              InfoRow('ألغتها الإدارة', '${s.failedBy['admin'] ?? 0}'),
              InfoRow('قيمة المبيعات الضائعة', money(s.failedSales)),
            ],
          ),
        ),
        gap,
        RankList(title: 'أعلى المتاجر مبيعًا', rows: ranking(s.stores), format: money),
        gap,
        RankList(title: 'أعلى السائقين دخلًا', rows: ranking(s.drivers), format: money),
        gap,
        OutlinedButton.icon(
          icon: const Icon(Icons.copy_rounded),
          label: const Text('نسخ الأرقام اليومية (تُلصق في Excel)'),
          onPressed: () => copyTable(context, [
            [
              'اليوم',
              'جديدة',
              'مسلّمة',
              'لم تكتمل',
              'المبيعات',
              'التوصيل',
              'أجر السائقين',
              'ربح التطبيق',
              'استلمت',
              'دفعت',
            ],
            for (final k in keys)
              if (days[k] case final DayStats d)
                [
                  k,
                  d.placed,
                  d.orders,
                  d.failed,
                  d.sales,
                  d.deliveryFees,
                  d.driverPay,
                  d.platform,
                  d.paidIn,
                  d.paidOut,
                ],
          ]),
        ),
      ],
    );
  }
}

/// Puts a table on the clipboard. Tabs make every spreadsheet split it.
Future<void> copyTable(BuildContext context, List<List<Object>> rows) async {
  await Clipboard.setData(ClipboardData(text: rows.map((r) => r.join('\t')).join('\n')));
  if (context.mounted) showMessage(context, 'اتنسخ. افتح Excel والصقه.');
}
