import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../data/auth_repository.dart';
import '../../data/catalog_repository.dart';
import '../../models/catalog.dart';
import '../../state/session.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import 'widgets/store_card.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ids = context.select<Session, List<String>>((s) => s.user?.favorites ?? const []);
    return Scaffold(
      appBar: AppBar(title: const Text('متاجري المفضلة')),
      body: StreamView<List<Store>>(
        id: ids.join(','),
        stream: () => sl<CatalogRepository>().storesById(ids).asStream(),
        builder: (_, stores) => stores.isEmpty
            ? const MessageView(
                icon: Icons.favorite_border_rounded,
                title: 'لا توجد متاجر مفضلة',
                message: 'اضغط على القلب داخل أي متجر ليظهر هنا',
              )
            : PageWidth(
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: stores.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => StoreCard(stores[i]),
                ),
              ),
      ),
    );
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.storeId, {super.key});

  final String storeId;

  @override
  Widget build(BuildContext context) {
    final on = context.select<Session, bool>((s) => s.user?.favorites.contains(storeId) ?? false);
    return IconButton(
      tooltip: on ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
      isSelected: on,
      selectedIcon: const Icon(Icons.favorite_rounded, color: Colors.redAccent),
      icon: const Icon(Icons.favorite_border_rounded),
      onPressed: () => tryAction(context, () => sl<AuthRepository>().setFavorite(storeId, !on)),
    );
  }
}
