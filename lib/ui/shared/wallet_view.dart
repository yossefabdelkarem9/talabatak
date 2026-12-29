import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/account_repository.dart';
import '../../models/account.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import 'period_picker.dart';

/// Balance and statement of a driver or a store. The owner and the admin see
/// exactly the same numbers.
class WalletView extends StatelessWidget {
  const WalletView({super.key, required this.accountId, this.action, this.refreshKey});

  final String accountId;

  /// Extra button under the balance (the admin's "record payment").
  final Widget Function(Account account)? action;
  final Object? refreshKey;

  @override
  Widget build(BuildContext context) {
    final accounts = sl<AccountRepository>();
    return StreamView<Account?>(
      id: accountId,
      stream: () => accounts.watch(accountId),
      builder: (context, account) {
        if (account == null) {
          return const MessageView(icon: Icons.account_balance_wallet_rounded, title: 'لا يوجد حساب بعد');
        }
        return PageWidth(
          child: PagedList<AccountEntry>(
            // A new order or payment changes the balance: read the list again.
            id: (accountId, account.orders, account.balance, refreshKey),
            pager: () => accounts.entries(accountId),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Balance(account),
                if (action != null) ...[const SizedBox(height: 12), action!(account)],
                const SizedBox(height: 12),
                _Report(account),
                const SectionTitle('كشف الحساب'),
              ],
            ),
            itemBuilder: (_, e) => _EntryRow(e, isDriver: account.isDriver),
            empty: const MessageView(icon: Icons.receipt_long_rounded, title: 'لا توجد حركات بعد'),
          ),
        );
      },
    );
  }
}

/// One sentence that says who owes whom.
String balanceText(Account a) => a.balance == 0
    ? 'الحساب متساوٍ'
    : a.balance > 0
    ? 'مستحق له من الإدارة'
    : 'مطلوب منه للإدارة';

Color balanceColor(Account a) => a.balance == 0
    ? AppColors.textSecondary
    : a.balance > 0
    ? AppColors.success
    : AppColors.orangeAccent;

class _Balance extends StatelessWidget {
  const _Balance(this.account);

  final Account account;

  @override
  Widget build(BuildContext context) {
    final a = account;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(balanceText(a), style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary)),
          Text(money(a.balance.abs()), style: AppTypography.displayMedium.copyWith(color: balanceColor(a))),
          const Divider(height: 24),
          InfoRow(a.isDriver ? 'أرباح التوصيل' : 'صافي المبيعات', money(a.earned)),
          if (a.isDriver) InfoRow('نقدية محصّلة من العملاء', money(a.collected)),
          if (a.isDriver || a.paidIn > 0) InfoRow('دفعه للإدارة', money(a.paidIn)),
          InfoRow('استلمه من الإدارة', money(a.paidOut)),
          InfoRow('طلبات مكتملة', '${a.orders}'),
        ],
      ),
    );
  }
}

class _Report extends StatelessWidget {
  const _Report(this.account);

  final Account account;

  @override
  Widget build(BuildContext context) => PeriodPicker(
    builder: (_, period) => StreamView<Map<String, DayTotals>>(
      id: (account.id, period),
      stream: () => sl<AccountRepository>().watchDays(account.id, period.days),
      builder: (_, days) {
        final t = days.values.fold(const DayTotals(), (sum, d) => sum + d);
        const gap = SizedBox(height: 12);
        return Column(
          children: [
            Panel(
              child: Column(
                children: [
                  InfoRow('طلبات', '${t.orders}'),
                  InfoRow(account.isDriver ? 'أرباح التوصيل' : 'صافي المبيعات', money(t.earned)),
                  if (account.isDriver) InfoRow('نقدية محصّلة', money(t.collected)),
                  if (!account.isDriver && t.orders > 0)
                    InfoRow('متوسط قيمة الطلب', money(t.sales / t.orders)),
                ],
              ),
            ),
            if (period.days > 1) ...[
              gap,
              BarChart(
                title: account.isDriver ? 'الأرباح يوميًا' : 'المبيعات يوميًا',
                format: money,
                bars: [
                  for (final k in dayKeys(period.days)) (label: shortDay(k), value: days[k]?.earned ?? 0),
                ],
              ),
            ],
            if (!account.isDriver && t.orders > 0) ...[
              gap,
              RankList(
                title: 'الأكثر مبيعًا',
                format: money,
                rows: [
                  for (final p in ranked(t.products))
                    (name: p.name, value: p.amount, detail: 'عدد ${p.count}'),
                ],
              ),
              gap,
              BarChart(
                title: 'الطلبات حسب ساعة التسليم',
                bars: hourBars(t.hours),
                format: (v) => '${v.round()} طلب',
              ),
            ],
          ],
        );
      },
    ),
  );
}

class _EntryRow extends StatelessWidget {
  const _EntryRow(this.entry, {required this.isDriver});

  final AccountEntry entry;
  final bool isDriver;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final (title, detail) = switch (e.kind) {
      'paidIn' => ('دفع للإدارة', e.note),
      'paidOut' => ('استلم من الإدارة', e.note),
      _ => (
        'طلب ${e.code}',
        isDriver ? 'أرباح ${money(e.earned)} • حصّل ${money(e.collected)}' : 'مبيعات ${money(e.sales)}',
      ),
    };
    final positive = e.balanceChange >= 0;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.titleMedium),
                if (detail.isNotEmpty) Text(detail, style: AppTypography.bodySmall),
                Text(dateTime(e.createdAt), style: AppTypography.caption),
              ],
            ),
          ),
          Text(
            '${positive ? '+' : '−'} ${money(e.balanceChange.abs())}',
            style: AppTypography.titleMedium.copyWith(
              color: positive ? AppColors.success : AppColors.orangeAccent,
            ),
          ),
        ],
      ),
    );
  }
}
