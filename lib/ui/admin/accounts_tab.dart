import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../data/account_repository.dart';
import '../../models/account.dart';
import '../../models/search_index.dart';
import '../shared/wallet_view.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import 'analytics_view.dart';

enum _Part {
  overview('نظرة عامة'),
  drivers('السائقون'),
  stores('المتاجر'),
  payments('المدفوعات');

  const _Part(this.label);
  final String label;
}

/// All the money: reports, the balance of every driver and store, and every
/// payment.
class AccountsTab extends StatefulWidget {
  const AccountsTab({super.key});

  @override
  State<AccountsTab> createState() => _AccountsTabState();
}

class _AccountsTabState extends State<AccountsTab> {
  _Part _part = _Part.overview;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(
          children: [
            for (final p in _Part.values)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  label: Text(p.label),
                  selected: p == _part,
                  onSelected: (_) => setState(() => _part = p),
                ),
              ),
          ],
        ),
      ),
      Expanded(
        child: switch (_part) {
          _Part.overview => const AnalyticsView(),
          _Part.drivers => const _Accounts(key: ValueKey('driver'), type: 'driver'),
          _Part.stores => const _Accounts(key: ValueKey('merchant'), type: 'merchant'),
          _Part.payments => const _Payments(),
        },
      ),
    ],
  );
}

enum _Filter {
  all('الكل'),
  owes('عليه للإدارة'),
  owed('له عند الإدارة');

  const _Filter(this.label);
  final String label;

  bool accepts(Account a) => switch (this) {
    all => true,
    owes => a.balance < 0,
    owed => a.balance > 0,
  };
}

/// Balances of all drivers, or of all stores.
class _Accounts extends StatefulWidget {
  const _Accounts({super.key, required this.type});

  final String type;

  @override
  State<_Accounts> createState() => _AccountsState();
}

class _AccountsState extends State<_Accounts> {
  _Filter _filter = _Filter.all;
  String _query = '';

  @override
  Widget build(BuildContext context) => PageWidth(
    child: StreamView<List<Account>>(
      stream: () => sl<AccountRepository>().watchAll(widget.type),
      builder: (context, all) {
        final words = normalizeArabic(_query);
        final list = all.where((a) => _filter.accepts(a) && normalizeArabic(a.name).contains(words)).toList()
          // The largest amounts first, then the busiest.
          ..sort((a, b) {
            final byBalance = b.balance.abs().compareTo(a.balance.abs());
            return byBalance != 0 ? byBalance : b.orders.compareTo(a.orders);
          });
        double sum(double Function(Account) value) => all.fold(0.0, (total, a) => total + value(a));
        final header = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Panel(
              child: Column(
                children: [
                  if (widget.type == 'driver')
                    InfoRow(
                      'نقدية مع السائقين',
                      money(sum((a) => a.balance < 0 ? -a.balance : 0)),
                      strong: true,
                      color: AppColors.orangeAccent,
                    ),
                  if (widget.type == 'merchant' || sum((a) => a.balance > 0 ? a.balance : 0) > 0)
                    InfoRow(
                      'مستحق عليك دفعه',
                      money(sum((a) => a.balance > 0 ? a.balance : 0)),
                      strong: true,
                    ),
                  InfoRow('أرباحهم منذ البداية', money(sum((a) => a.earned))),
                  InfoRow('طلبات منذ البداية', '${sum((a) => a.orders.toDouble()).round()}'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(labelText: 'بحث بالاسم', prefixIcon: Icon(Icons.search)),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final f in _Filter.values)
                  ChoiceChip(
                    label: Text('${f.label} (${all.where(f.accepts).length})'),
                    selected: f == _filter,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('نسخ لـ Excel'),
                  onPressed: () => copyTable(context, [
                    ['الاسم', 'طلبات', 'الأرباح', 'حصّل', 'دفع للإدارة', 'استلم من الإدارة', 'الرصيد'],
                    for (final a in list)
                      [a.name, a.orders, a.earned, a.collected, a.paidIn, a.paidOut, a.balance],
                  ]),
                ),
              ],
            ),
          ],
        );
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: list.isEmpty ? 2 : list.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) => i == 0
              ? header
              : list.isEmpty
              ? const MessageView(icon: Icons.account_balance_wallet_rounded, title: 'لا توجد حسابات')
              : _AccountRow(list[i - 1]),
        );
      },
    ),
  );
}

class _Payments extends StatelessWidget {
  const _Payments();

  @override
  Widget build(BuildContext context) => PageWidth(
    child: PagedList<Payment>(
      pager: sl<AccountRepository>().payments,
      empty: const MessageView(
        icon: Icons.payments_rounded,
        title: 'لا توجد مدفوعات بعد',
        message: 'سجّل دفعة من صفحة السائق أو المتجر',
      ),
      itemBuilder: (_, p) => Panel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              p.incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: p.incoming ? AppColors.success : AppColors.orangeAccent,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${p.incoming ? 'استلمنا من' : 'دفعنا إلى'} ${p.name}',
                    style: AppTypography.titleMedium,
                  ),
                  if (p.note.isNotEmpty) Text(p.note, style: AppTypography.bodySmall),
                  Text(
                    '${dateTime(p.createdAt)} • ${p.isDriver ? 'سائق' : 'متجر'}'
                    '${p.byName.isEmpty ? '' : ' • سجّلها ${p.byName}'}',
                    style: AppTypography.caption,
                  ),
                ],
              ),
            ),
            Text(money(p.amount), style: AppTypography.titleMedium),
          ],
        ),
      ),
    ),
  );
}

class _AccountRow extends StatelessWidget {
  const _AccountRow(this.account);

  final Account account;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: () => Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(account.name)),
          body: WalletView(
            accountId: account.id,
            action: (a) => AppButton(
              label: 'تسجيل دفعة',
              icon: Icons.payments_rounded,
              onPressed: () => _recordPayment(context, a),
            ),
          ),
        ),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(account.name, style: AppTypography.titleMedium),
              Text('${balanceText(account)} • ${account.orders} طلب', style: AppTypography.bodySmall),
            ],
          ),
        ),
        Text(
          money(account.balance.abs()),
          style: AppTypography.titleLarge.copyWith(color: balanceColor(account)),
        ),
      ],
    ),
  );
}

Future<void> _recordPayment(BuildContext context, Account account) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _PaymentSheet(account),
);

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet(this.account);

  final Account account;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final _form = GlobalKey<FormState>();
  final _accounts = sl<AccountRepository>();
  late final _paymentId = _accounts.newPaymentId();
  late final _amount = TextEditingController(
    text: widget.account.balance == 0
        ? ''
        : widget.account.balance.abs().toStringAsFixed(2).replaceFirst('.00', ''),
  );
  final _note = TextEditingController();
  late bool _incoming = widget.account.isDriver && widget.account.balance <= 0;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await _accounts.recordPayment(
      accountId: widget.account.id,
      paymentId: _paymentId,
      amount: parseNumber(_amount.text)!,
      incoming: _incoming,
      note: _note.text.trim(),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('تسجيل دفعة • ${widget.account.name}', style: AppTypography.headlineSmall),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('استلمت منه')),
                ButtonSegment(value: false, label: Text('دفعت له')),
              ],
              selected: {_incoming},
              onSelectionChanged: (s) => setState(() => _incoming = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('payment-amount'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'المبلغ (ج.م)'),
              validator: Validators.amount('المبلغ', min: 0.01, max: 1000000),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
            ),
            AppButton(label: 'حفظ الدفعة', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
