import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/catalog_repository.dart';
import '../../models/catalog.dart';
import '../customer/widgets/product_widgets.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import 'product_form_screen.dart';

/// The owner's menu: sections, products, prices, offers and availability.
class MenuTab extends StatelessWidget {
  const MenuTab({super.key, required this.store});

  final Store store;

  static const _none = 'بدون قسم';

  Future<void> _edit(BuildContext context, List<Product> all, [Product? product, String section = '']) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => ProductFormScreen(
            store: store,
            product: product,
            section: section,
            nextOrder: all.isEmpty ? 0 : all.last.sortOrder + 1,
          ),
        ),
      );

  Future<void> _addSection(BuildContext context) async {
    final name = await askText(context, title: 'قسم جديد', label: 'اسم القسم', maxLength: 40);
    if (name == null || !context.mounted) return;
    await tryAction(context, () async {
      if (store.sections.contains(name)) throw const AppException('هذا القسم موجود بالفعل.');
      await sl<CatalogRepository>().updateStore(store.id, {
        'sections': [...store.sections, name],
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamView<List<Product>>(
      id: store.id,
      stream: () => sl<CatalogRepository>().watchProducts(store.id),
      builder: (context, products) {
        final loose = products.where((p) => !store.sections.contains(p.section)).toList();
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => _edit(context, products),
            icon: const Icon(Icons.add_rounded),
            label: const Text('صنف جديد'),
          ),
          body: PageWidth(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                OutlinedButton.icon(
                  onPressed: () => _addSection(context),
                  icon: const Icon(Icons.create_new_folder_rounded),
                  label: const Text('إضافة قسم'),
                ),
                if (products.isEmpty && store.sections.isEmpty)
                  const MessageView(
                    icon: Icons.menu_book_rounded,
                    title: 'المنيو فارغ',
                    message: 'أضف قسمًا مثل «سندوتشات» ثم أضف أصنافك',
                  ),
                for (final s in store.sections)
                  _Section(
                    store: store,
                    name: s,
                    products: products.where((p) => p.section == s).toList(),
                    onAdd: () => _edit(context, products, null, s),
                    onEdit: (p) => _edit(context, products, p),
                    editable: true,
                  ),
                if (loose.isNotEmpty)
                  _Section(
                    store: store,
                    name: _none,
                    products: loose,
                    onAdd: () => _edit(context, products),
                    onEdit: (p) => _edit(context, products, p),
                    editable: false,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.store,
    required this.name,
    required this.products,
    required this.onAdd,
    required this.onEdit,
    required this.editable,
  });

  final Store store;
  final String name;
  final List<Product> products;
  final VoidCallback onAdd;
  final ValueChanged<Product> onEdit;
  final bool editable;

  Future<void> _rename(BuildContext context) async {
    final next = await askText(
      context,
      title: 'تعديل القسم',
      label: 'اسم القسم',
      initial: name,
      maxLength: 40,
    );
    if (next == null || next == name || !context.mounted) return;
    await tryAction(context, () async {
      if (store.sections.contains(next)) throw const AppException('هذا القسم موجود بالفعل.');
      await sl<CatalogRepository>().changeSection(store, name, next);
    });
  }

  Future<void> _remove(BuildContext context) async {
    final yes = await confirm(
      context,
      title: 'حذف قسم «$name»؟',
      message: 'أصنافه لن تُحذف، وستبقى بدون قسم.',
      action: 'حذف',
      danger: true,
    );
    if (yes && context.mounted) {
      await tryAction(context, () => sl<CatalogRepository>().changeSection(store, name, null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = sl<CatalogRepository>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          name,
          trailing: PopupMenuButton<VoidCallback>(
            tooltip: 'خيارات القسم',
            onSelected: (run) => run(),
            itemBuilder: (_) => [
              PopupMenuItem(value: onAdd, child: const Text('إضافة صنف')),
              if (editable) ...[
                PopupMenuItem(value: () => _rename(context), child: const Text('تعديل الاسم')),
                PopupMenuItem(value: () => _remove(context), child: const Text('حذف القسم')),
              ],
            ],
          ),
        ),
        if (products.isEmpty) Text('لا توجد أصناف في هذا القسم', style: AppTypography.bodySmall),
        for (final p in products)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: const EdgeInsets.all(10),
              onTap: () => onEdit(p),
              child: Row(
                children: [
                  AppImage(p.imageUrl, width: 56, height: 56, fallback: Icons.fastfood_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.name, style: AppTypography.titleMedium),
                        PriceText(p),
                        if (p.hasOffer) Pill('عرض ${p.offerPercent}%', color: AppColors.orangeAccent),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      Switch(
                        value: p.isAvailable,
                        onChanged: (v) => tryAction(context, () => catalog.setAvailable(store.id, p.id, v)),
                      ),
                      Text(p.isAvailable ? 'متاح' : 'غير متاح', style: AppTypography.caption),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
