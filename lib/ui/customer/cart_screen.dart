import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/cart.dart';
import '../../state/cart.dart';
import '../router.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/feedback.dart';
import 'widgets/product_widgets.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  /// The cart may be days old: bring in today's prices before showing totals.
  Future<void> _refresh() async {
    try {
      final changes = await context.read<Cart>().refresh();
      if (changes.isNotEmpty && mounted) await showCartChanges(context, changes);
    } on AppException {
      // Offline. The server checks every price again anyway.
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    if (cart.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('السلة')),
        body: MessageView(
          icon: Icons.shopping_cart_outlined,
          title: 'السلة فارغة',
          message: 'أضف أصنافًا من أي متجر، أو من أكثر من متجر في نفس الطلب',
          actionLabel: 'تصفح المتاجر',
          onAction: () => context.go(Routes.home),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('السلة'),
        actions: [
          TextButton(
            onPressed: () async {
              if (await confirm(context, title: 'إفراغ السلة؟', action: 'إفراغ', danger: true)) cart.clear();
            },
            child: const Text('إفراغ'),
          ),
        ],
      ),
      body: PageWidth(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final g in cart.groups)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: _StoreGroup(g)),
            Panel(child: CartTotals(cart)),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: AppButton(
            label: cart.canCheckout ? 'متابعة الطلب • ${money(cart.total)}' : 'أكمل الحد الأدنى للمتاجر',
            onPressed: cart.canCheckout ? () async => context.push(Routes.checkout) : null,
          ),
        ),
      ),
    );
  }
}

Future<void> showCartChanges(BuildContext context, List<String> changes) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('تم تحديث السلة', style: AppTypography.headlineSmall),
    content: Text(changes.map((c) => '• $c').join('\n'), style: AppTypography.bodyMedium),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('حسنًا'))],
  ),
);

class CartTotals extends StatelessWidget {
  const CartTotals(this.cart, {super.key});

  final Cart cart;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      InfoRow('الأصناف', money(cart.subtotal)),
      InfoRow('التوصيل من ${storesCount(cart.storeCount)}', money(cart.deliveryFee)),
      const Divider(),
      InfoRow('الإجمالي', money(cart.total), strong: true),
      Text(
        'التوصيل ${money(cart.config.baseDeliveryFee)} حتى ${storesCount(cart.config.storesInBaseFee)}، '
        'وكل متجر إضافي ${money(cart.config.extraStoreFee)}',
        style: AppTypography.bodySmall,
      ),
    ],
  );
}

class _StoreGroup extends StatelessWidget {
  const _StoreGroup(this.group);

  final CartGroup group;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<Cart>();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => context.push(Routes.store(group.storeId)),
            child: Row(
              children: [
                const Icon(Icons.storefront_rounded, size: 20, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(child: Text(group.storeName, style: AppTypography.titleLarge)),
                Text(money(group.subtotal), style: AppTypography.titleMedium),
              ],
            ),
          ),
          for (final line in group.lines) ...[
            const Divider(height: 20),
            Text(line.name, style: AppTypography.titleMedium),
            if (line.choices.isNotEmpty) Text(line.choices, style: AppTypography.bodySmall),
            if (line.notes.isNotEmpty) Text(line.notes, style: AppTypography.bodySmall),
            Row(
              children: [
                Expanded(child: Text(money(line.total), style: AppTypography.bodyMedium)),
                QuantityStepper(value: line.quantity, onChanged: (q) => cart.setQuantity(line.key, q)),
              ],
            ),
          ],
          if (group.missing > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'أضف ${money(group.missing)} للوصول إلى الحد الأدنى لهذا المتجر',
                style: AppTypography.bodySmall.copyWith(color: AppColors.warning),
              ),
            ),
        ],
      ),
    );
  }
}
