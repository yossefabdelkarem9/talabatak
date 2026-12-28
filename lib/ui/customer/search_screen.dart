import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../data/catalog_repository.dart';
import '../../models/search_index.dart';
import '../router.dart';
import '../widgets/common.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  SearchIndex? _index;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final index = await sl<CatalogRepository>().searchIndex();
      if (mounted) setState(() => _index = index);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: TextField(
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(hintText: 'مطعم أو محل أو صنف', isDense: true),
            onChanged: (q) => setState(() => _query = q),
          ),
        ),
      ),
      body: PageWidth(child: _results()),
    );
  }

  Widget _results() {
    if (_error != null) return MessageView.error(_error!, onRetry: _load);
    if (_index == null) return const LoadingView();
    if (_query.trim().isEmpty) {
      return const MessageView(icon: Icons.search_rounded, title: 'اكتب ما تبحث عنه');
    }
    final hits = _index!.find(_query);
    if (hits.isEmpty) {
      return MessageView(icon: Icons.search_off_rounded, title: 'لا توجد نتائج لـ «${_query.trim()}»');
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: hits.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final hit = hits[i];
        return Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: () => context.push(Routes.store(hit.storeId)),
          child: Row(
            children: [
              Icon(
                hit.product == null ? Icons.storefront_rounded : Icons.fastfood_rounded,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hit.product ?? hit.storeName, style: AppTypography.titleMedium),
                    Text(
                      hit.product == null ? 'متجر' : 'من ${hit.storeName}',
                      style: AppTypography.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
