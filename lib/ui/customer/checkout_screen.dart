import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/order_repository.dart';
import '../../state/address_book.dart';
import '../../state/cart.dart';
import '../router.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import 'cart_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _orders = sl<OrderRepository>();
  final _note = TextEditingController();
  bool _removeMissing = false;

  /// Fixed for the life of this screen: retrying never creates a second order.
  late final String _orderId = _orders.newOrderId();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cart = context.read<Cart>();
    final address = context.read<AddressBook>().selected;
    if (address == null) throw const AppException('اختر عنوان التوصيل أولًا.');
    try {
      await _orders.create(
        orderId: _orderId,
        addressId: address.id,
        lines: cart.lines,
        expectedTotal: cart.total,
        note: _note.text.trim(),
        removeMissing: _removeMissing,
      );
    } on AppException {
      // Prices, stock or opening hours may have moved: show what changed.
      final changes = await cart.refresh().catchError((_) => <String>[]);
      if (changes.isNotEmpty && mounted) {
        await showCartChanges(context, changes);
        if (mounted && cart.isEmpty) context.go(Routes.home);
        return;
      }
      rethrow;
    }
    if (!mounted) return;
    final router = GoRouter.of(context);
    cart.clear();
    router
      ..go(Routes.home)
      ..push(Routes.order(_orderId));
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    final book = context.watch<AddressBook>();
    final address = book.selected;
    return Scaffold(
      appBar: AppBar(title: const Text('تأكيد الطلب')),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('عنوان التوصيل', style: AppTypography.headlineSmall),
            const SizedBox(height: 8),
            Panel(
              onTap: () => context.push(address == null ? Routes.addressForm : Routes.addresses),
              child: Row(
                children: [
                  const Icon(Icons.location_on_rounded, color: AppColors.orangeAccent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: book.isLoading
                        ? const Text('جاري التحميل…')
                        : address == null
                        ? const Text('أضف عنوان التوصيل', style: AppTypography.titleMedium)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(address.label, style: AppTypography.titleMedium),
                              Text(address.full, style: AppTypography.bodySmall),
                            ],
                          ),
                  ),
                  Text(
                    address == null ? 'إضافة' : 'تغيير',
                    style: const TextStyle(color: AppColors.electricBlueLight),
                  ),
                ],
              ),
            ),
            const SectionTitle('ملخص الطلب'),
            for (final g in cart.groups)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  child: InfoRow(
                    '${g.storeName}\n${g.lines.map((l) => '${l.quantity}× ${l.name}${l.choices.isEmpty ? '' : ' (${l.choices})'}').join('، ')}',
                    money(g.subtotal),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLength: 300,
              decoration: const InputDecoration(labelText: 'ملاحظة على الطلب (اختياري)'),
            ),
            const SizedBox(height: 8),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('لو صنف غير متوفر', style: AppTypography.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (value, label) in const [
                        (false, 'اسألني قبل أي تعديل'),
                        (true, 'احذف الناقص وأكمل'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _removeMissing == value,
                          onSelected: (_) => setState(() => _removeMissing = value),
                        ),
                    ],
                  ),
                  Text(
                    _removeMissing
                        ? 'يقل الإجمالي بقيمة الناقص. أي بديل يحتاج موافقتك أولًا.'
                        : 'يقترح المتجر التعديل وتوافق عليه أو ترفضه.',
                    style: AppTypography.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Panel(
              child: Row(
                children: [
                  Icon(Icons.payments_rounded, color: AppColors.success),
                  SizedBox(width: 12),
                  Expanded(child: Text('الدفع نقدًا عند الاستلام', style: AppTypography.titleMedium)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Panel(child: CartTotals(cart)),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AppButton(
            label: cart.config.acceptingOrders
                ? 'تأكيد الطلب • ${money(cart.total)}'
                : cart.config.stopMessage,
            onPressed: cart.config.acceptingOrders && cart.canCheckout && address != null ? _submit : null,
          ),
        ),
      ),
    );
  }
}
