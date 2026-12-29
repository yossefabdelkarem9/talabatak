import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/catalog_repository.dart';
import '../../data/order_repository.dart';
import '../../models/catalog.dart';
import '../../models/order.dart';
import '../../models/search_index.dart';
import '../../state/address_book.dart';
import '../../state/live_config.dart';
import '../router.dart';
import '../shared/new_items_alert.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import 'widgets/product_widgets.dart';
import 'widgets/store_card.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.uid});

  final String uid;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _catalog = sl<CatalogRepository>();

  @override
  Widget build(BuildContext context) {
    return PageWidth(
      child: PagedList<Store>(
        pager: _catalog.stores,
        header: _Header(uid: widget.uid, catalog: _catalog),
        itemBuilder: (_, store) => StoreCard(store),
        empty: const MessageView(
          icon: Icons.storefront_rounded,
          title: 'لا توجد متاجر بعد',
          message: 'ستظهر المتاجر هنا فور انضمامها',
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.uid, required this.catalog});

  final String uid;
  final CatalogRepository catalog;

  @override
  Widget build(BuildContext context) {
    final address = context.watch<AddressBook>().selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => context.push(Routes.addresses),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                const Icon(Icons.location_on_rounded, color: AppColors.orangeAccent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('التوصيل إلى', style: AppTypography.bodySmall),
                      Text(
                        address == null ? 'أضف عنوان التوصيل' : '${address.label} • ${address.line}',
                        style: AppTypography.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.expand_more_rounded, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          onTap: () => context.push(Routes.search),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'ابحث عن مطعم أو محل أو صنف',
                  style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
        const _ClosedNotice(),
        _ActiveOrder(uid: uid),
        const SectionTitle('الأقسام'),
        SizedBox(
          height: 104,
          child: StreamView<List<Category>>(
            stream: catalog.watchCategories,
            builder: (_, categories) => ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _CategoryTile(categories[i]),
            ),
          ),
        ),
        _Offers(catalog: catalog),
        const SectionTitle('المتاجر'),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(this.category);

  final Category category;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      child: Panel(
        padding: const EdgeInsets.all(6),
        onTap: () => context.push(Routes.category(category.id)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(category.icon.isEmpty ? '🛍️' : category.icon, style: const TextStyle(fontSize: 30)),
            const SizedBox(height: 4),
            Text(
              category.name,
              style: AppTypography.labelMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown while the admin has stopped new orders.
class _ClosedNotice extends StatelessWidget {
  const _ClosedNotice();

  @override
  Widget build(BuildContext context) {
    final config = context.watch<LiveConfig>().value;
    if (config.acceptingOrders) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: AppColors.errorBg,
        child: Row(
          children: [
            const Icon(Icons.pause_circle_rounded, color: AppColors.error),
            const SizedBox(width: 12),
            Expanded(child: Text(config.stopMessage, style: AppTypography.titleMedium)),
          ],
        ),
      ),
    );
  }
}

/// The latest running order, one tap away. Hidden when there is none.
class _ActiveOrder extends StatelessWidget {
  const _ActiveOrder({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) {
    return StreamView<List<Order>>(
      stream: () => sl<OrderRepository>().watchMine(uid, limit: 5),
      loading: const SizedBox.shrink(),
      builder: (context, orders) {
        final waiting = orders.where((o) => o.waitingForCustomer.isNotEmpty);
        final order = waiting.firstOrNull ?? orders.where((o) => o.active).firstOrNull;
        final asks = waiting.isNotEmpty;
        final banner = order == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Panel(
                  color: asks ? AppColors.warningBg : AppColors.electricBlueGlow,
                  onTap: () => context.push(Routes.order(order.id)),
                  child: Row(
                    children: [
                      Icon(
                        asks ? Icons.help_rounded : Icons.delivery_dining_rounded,
                        color: asks ? AppColors.warning : AppColors.electricBlueLight,
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              asks
                                  ? '${order.waitingForCustomer.first.name}: صنف ناقص، راجع التعديل'
                                  : order.status.label,
                              style: AppTypography.titleMedium,
                            ),
                            Text('طلب رقم ${order.code} • اضغط للمتابعة', style: AppTypography.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
        return NewItemsAlert(
          ids: {
            for (final o in waiting)
              for (final s in o.waitingForCustomer) s.change!.id,
          },
          message: 'متجر يحتاج موافقتك على تعديل طلبك',
          child: banner,
        );
      },
    );
  }
}

class _Offers extends StatefulWidget {
  const _Offers({required this.catalog});

  final CatalogRepository catalog;

  @override
  State<_Offers> createState() => _OffersState();
}

class _OffersState extends State<_Offers> {
  List<Offer> _offers = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final offers = await widget.catalog.offers();
      if (mounted) setState(() => _offers = offers);
    } on AppException {
      // Offers are a bonus; the page works without them.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_offers.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('عروض اليوم'),
        SizedBox(
          height: 188,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _offers.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final Offer(:store, :product) = _offers[i];
              return SizedBox(
                width: 156,
                child: Panel(
                  padding: const EdgeInsets.all(10),
                  onTap: () => showProduct(context, store, product),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          AppImage(
                            product.imageUrl,
                            width: 136,
                            height: 84,
                            fallback: Icons.fastfood_rounded,
                          ),
                          Padding(
                            padding: const EdgeInsets.all(4),
                            child: ColoredBox(
                              color: AppColors.background,
                              child: Pill('خصم ${product.offerPercent}%', color: AppColors.orangeAccent),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        product.name,
                        style: AppTypography.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        store.name,
                        style: AppTypography.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Flexible(child: FittedBox(child: PriceText(product))),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
