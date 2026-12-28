import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../data/catalog_repository.dart';
import '../../models/catalog.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import 'widgets/cart_bar.dart';
import 'widgets/store_card.dart';

class CategoryScreen extends StatelessWidget {
  const CategoryScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  Widget build(BuildContext context) {
    final catalog = sl<CatalogRepository>();
    return Scaffold(
      appBar: AppBar(
        title: StreamView<List<Category>>(
          stream: catalog.watchCategories,
          loading: const SizedBox.shrink(),
          builder: (_, all) => Text(all.where((c) => c.id == categoryId).firstOrNull?.name ?? 'المتاجر'),
        ),
      ),
      body: PageWidth(
        child: PagedList<Store>(
          id: categoryId,
          pager: () => catalog.stores(categoryId: categoryId),
          itemBuilder: (_, store) => StoreCard(store),
          empty: const MessageView(icon: Icons.storefront_rounded, title: 'لا توجد متاجر في هذا القسم بعد'),
        ),
      ),
      bottomNavigationBar: const SafeArea(child: CartBar()),
    );
  }
}
