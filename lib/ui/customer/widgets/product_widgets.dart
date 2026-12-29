import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/cart.dart';
import '../../../models/catalog.dart';
import '../../../state/cart.dart';
import '../../shared/options_picker.dart';
import '../../widgets/app_button.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';

class PriceText extends StatelessWidget {
  const PriceText(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          money(product.unitPrice),
          style: AppTypography.titleMedium.copyWith(color: AppColors.orangeAccent),
        ),
        if (product.hasOffer)
          Text(
            money(product.price),
            style: AppTypography.bodySmall.copyWith(decoration: TextDecoration.lineThrough),
          ),
      ],
    );
  }
}

class QuantityStepper extends StatelessWidget {
  const QuantityStepper({super.key, required this.value, required this.onChanged, this.min = 0, this.max});

  final int value;
  final int min;
  final int? max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          tooltip: 'زيادة',
          onPressed: value < (max ?? CartLine.maxQuantity) ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_rounded),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 36),
          child: Text('$value', textAlign: TextAlign.center, style: AppTypography.titleLarge),
        ),
        IconButton.filledTonal(
          tooltip: value == 1 && min == 0 ? 'حذف' : 'تقليل',
          onPressed: value > min ? () => onChanged(value - 1) : null,
          icon: Icon(value == 1 && min == 0 ? Icons.delete_outline_rounded : Icons.remove_rounded),
        ),
      ],
    );
  }
}

class ProductTile extends StatelessWidget {
  const ProductTile({super.key, required this.store, required this.product});

  final Store store;
  final Product product;

  @override
  Widget build(BuildContext context) {
    final inCart = context.select<Cart, int>((c) => c.quantityOf(store.id, product.id));
    final canOrder = store.isOpen && product.isAvailable;
    return Opacity(
      opacity: product.isAvailable ? 1 : 0.5,
      child: Panel(
        padding: const EdgeInsets.all(12),
        onTap: () => showProduct(context, store, product),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.hasOffer) Pill('خصم ${product.offerPercent}%', color: AppColors.orangeAccent),
                  Text(product.name, style: AppTypography.titleMedium),
                  if (product.description.isNotEmpty)
                    Text(
                      product.description,
                      style: AppTypography.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 4),
                  PriceText(product),
                  if (!product.isAvailable) Text('غير متاح الآن', style: AppTypography.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              children: [
                AppImage(product.imageUrl, width: 84, height: 84, fallback: Icons.fastfood_rounded),
                if (canOrder)
                  TextButton.icon(
                    onPressed: () => product.needsChoice
                        ? showProduct(context, store, product)
                        : addToCart(context, store, product),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                    label: Text(inCart == 0 ? 'أضف' : 'أضف ($inCart)'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

bool addToCart(
  BuildContext context,
  Store store,
  Product product, {
  int quantity = 1,
  String notes = '',
  List<Selection> selection = const [],
}) {
  final problem = context.read<Cart>().add(
    store,
    product,
    quantity: quantity,
    notes: notes,
    selection: selection,
  );
  if (problem != null) showMessage(context, problem, isError: true);
  return problem == null;
}

Future<void> showProduct(BuildContext context, Store store, Product product) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _ProductSheet(store: store, product: product),
);

class _ProductSheet extends StatefulWidget {
  const _ProductSheet({required this.store, required this.product});

  final Store store;
  final Product product;

  @override
  State<_ProductSheet> createState() => _ProductSheetState();
}

class _ProductSheetState extends State<_ProductSheet> {
  final _notes = TextEditingController();
  int _quantity = 1;

  late List<Selection> _selection = firstSelection(widget.product);

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final reason = !widget.store.isOpen
        ? 'المتجر مغلق الآن'
        : p.isAvailable
        ? null
        : 'غير متاح الآن';
    final extras = p.optionsPrice(_selection);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (p.imageUrl.isNotEmpty) AppImage(p.imageUrl, width: double.infinity, height: 220),
          const SizedBox(height: 12),
          Text(p.name, style: AppTypography.headlineLarge),
          Text(widget.store.name, style: AppTypography.bodySmall),
          if (p.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(p.description, style: AppTypography.bodyMedium),
          ],
          const SizedBox(height: 8),
          PriceText(p),
          OptionsPicker(product: p, selection: _selection, onChanged: (s) => setState(() => _selection = s)),
          const SizedBox(height: 16),
          TextField(
            controller: _notes,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'ملاحظات للمتجر (اختياري)',
              hintText: 'مثال: بدون بصل',
            ),
          ),
          Row(
            children: [
              QuantityStepper(value: _quantity, min: 1, onChanged: (v) => setState(() => _quantity = v)),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label:
                      reason ??
                      (extras == null
                          ? 'أكمل الاختيارات'
                          : 'أضف • ${money((p.unitPrice + extras) * _quantity)}'),
                  onPressed: reason != null || extras == null
                      ? null
                      : () async {
                          final ok = addToCart(
                            context,
                            widget.store,
                            p,
                            quantity: _quantity,
                            notes: _notes.text.trim(),
                            selection: _selection,
                          );
                          if (ok) Navigator.pop(context);
                        },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
