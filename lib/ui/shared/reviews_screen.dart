import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/format.dart';
import '../../core/theme/app_typography.dart';
import '../../data/catalog_repository.dart';
import '../../models/catalog.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/stars.dart';

/// What customers wrote about a store. Only its owner and the admin see it.
class ReviewsScreen extends StatelessWidget {
  const ReviewsScreen({super.key, required this.store});

  final Store store;

  static Future<void> open(BuildContext context, Store store) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ReviewsScreen(store: store)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('تقييمات ${store.name}')),
    body: PageWidth(
      child: PagedList<Review>(
        pager: () => sl<CatalogRepository>().reviews(store.id),
        empty: const MessageView(icon: Icons.star_outline_rounded, title: 'لا توجد تقييمات بعد'),
        itemBuilder: (_, r) => Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TitleRow(r.customerName, Stars(r.stars), style: AppTypography.titleMedium),
              if (r.comment.isNotEmpty) Text(r.comment, style: AppTypography.bodyMedium),
              Text('طلب ${r.code} • ${dateTime(r.createdAt)}', style: AppTypography.caption),
            ],
          ),
        ),
      ),
    ),
  );
}
