import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_typography.dart';
import '../../../state/cart.dart';
import '../../router.dart';

/// "View cart" strip. Takes no space while the cart is empty.
class CartBar extends StatelessWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<Cart>();
    if (cart.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        onPressed: () => context.push(Routes.cart),
        child: Row(
          children: [
            const Icon(Icons.shopping_cart_rounded),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'السلة • ${itemsCount(cart.count)}${cart.storeCount > 1 ? ' من ${storesCount(cart.storeCount)}' : ''}',
                style: AppTypography.titleMedium,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(money(cart.subtotal), style: AppTypography.titleLarge),
          ],
        ),
      ),
    );
  }
}
