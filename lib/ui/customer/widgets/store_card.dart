import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../models/catalog.dart';
import '../../router.dart';
import '../../widgets/common.dart';

class StoreCard extends StatelessWidget {
  const StoreCard(this.store, {super.key});

  final Store store;

  @override
  Widget build(BuildContext context) {
    return Panel(
      padding: const EdgeInsets.all(12),
      onTap: () => context.push(Routes.store(store.id)),
      child: Row(
        children: [
          AppImage(store.logo.isEmpty ? store.cover : store.logo, width: 76, height: 76),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  store.name,
                  style: AppTypography.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (store.description.isNotEmpty)
                  Text(
                    store.description,
                    style: AppTypography.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                const SizedBox(height: 8),
                StoreFacts(store),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Open/closed, rating, time and minimum order, wrapping on small phones.
class StoreFacts extends StatelessWidget {
  const StoreFacts(this.store, {super.key});

  final Store store;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        store.isOpen
            ? const Pill('مفتوح', color: AppColors.success)
            : const Pill('مغلق', color: AppColors.error),
        if (store.reviewsCount > 0)
          Pill(store.rating.toStringAsFixed(1), icon: Icons.star_rounded, color: AppColors.warning),
        if (store.minutes > 0) Pill('${store.minutes} دقيقة', icon: Icons.schedule_rounded),
        if (store.minimumOrder > 0)
          Pill('أقل طلب ${money(store.minimumOrder)}', color: AppColors.textSecondary),
      ],
    );
  }
}
