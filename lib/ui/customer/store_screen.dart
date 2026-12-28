import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/catalog_repository.dart';
import '../../models/catalog.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import 'favorites_screen.dart';
import 'widgets/cart_bar.dart';
import 'widgets/product_widgets.dart';
import 'widgets/store_card.dart';

class StoreScreen extends StatelessWidget {
  const StoreScreen({super.key, required this.storeId});

  final String storeId;

  @override
  Widget build(BuildContext context) {
    final catalog = sl<CatalogRepository>();
    return Scaffold(
      body: StreamView<Store?>(
        id: storeId,
        stream: () => catalog.watchStore(storeId),
        builder: (_, store) => store == null || !store.isApproved
            ? const _Missing()
            : StreamView<List<Product>>(
                id: storeId,
                stream: () => catalog.watchProducts(storeId),
                builder: (_, products) => _StoreMenu(store: store, products: products),
              ),
      ),
      bottomNavigationBar: const SafeArea(child: CartBar()),
    );
  }
}

class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AppBar(),
      const Expanded(
        child: MessageView(icon: Icons.storefront_rounded, title: 'هذا المتجر غير متاح'),
      ),
    ],
  );
}

class _StoreMenu extends StatefulWidget {
  const _StoreMenu({required this.store, required this.products});

  final Store store;
  final List<Product> products;

  @override
  State<_StoreMenu> createState() => _StoreMenuState();
}

class _StoreMenuState extends State<_StoreMenu> {
  static const _offers = 'العروض';
  static const _other = 'أخرى';

  /// Null shows everything.
  String? _section;

  @override
  Widget build(BuildContext context) {
    final Store(:sections, :name, :cover, :description, :address) = widget.store;
    final groups = <String, List<Product>>{
      _offers: widget.products.where((p) => p.hasOffer && p.isAvailable).toList(),
      for (final s in sections) s: widget.products.where((p) => p.section == s).toList(),
      _other: widget.products.where((p) => !sections.contains(p.section)).toList(),
    }..removeWhere((_, list) => list.isEmpty);
    final shown = groups.entries.where(
      (g) => _section == null || !groups.containsKey(_section) || g.key == _section,
    );

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: cover.isEmpty ? null : 200,
          title: Text(name),
          actions: [FavoriteButton(widget.store.id)],
          flexibleSpace: cover.isEmpty
              ? null
              : FlexibleSpaceBar(
                  background: ShaderMask(
                    blendMode: BlendMode.darken,
                    shaderCallback: (r) => const LinearGradient(
                      colors: [Colors.black26, AppColors.background],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ).createShader(r),
                    child: AppImage(cover, width: double.infinity, height: 200, radius: 0),
                  ),
                ),
        ),
        SliverToBoxAdapter(
          child: PageWidth(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (description.isNotEmpty) Text(description, style: AppTypography.bodyMedium),
                  if (address.isNotEmpty) Text(address, style: AppTypography.bodySmall),
                  const SizedBox(height: 10),
                  StoreFacts(widget.store),
                  if (widget.store.hours case final h?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        h.from == h.to
                            ? 'مفتوح 24 ساعة'
                            : 'مواعيد العمل من ${clock(h.from)} إلى ${clock(h.to)}',
                        style: AppTypography.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (groups.length > 1)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        ChoiceChip(
                          label: const Text('الكل'),
                          selected: _section == null,
                          onSelected: (_) => setState(() => _section = null),
                        ),
                        for (final g in groups.keys)
                          ChoiceChip(
                            label: Text(g),
                            selected: _section == g,
                            onSelected: (_) => setState(() => _section = g),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        if (groups.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: MessageView(icon: Icons.menu_book_rounded, title: 'المتجر لم يضف أصنافًا بعد'),
          ),
        for (final MapEntry(key: title, value: products) in shown)
          SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: PageWidth(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SectionTitle(title),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: products.length,
                itemBuilder: (_, i) => PageWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: ProductTile(store: widget.store, product: products[i]),
                  ),
                ),
              ),
            ],
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}
