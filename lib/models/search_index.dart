import 'catalog.dart';
import 'parse.dart';

class SearchHit {
  const SearchHit({required this.storeId, required this.storeName, this.product});

  final String storeId;
  final String storeName;

  /// Null when the store itself matched.
  final String? product;
}

/// Names of every store and product in one document the server maintains, so
/// a whole search session costs a single read.
class SearchIndex {
  SearchIndex(this._stores);

  factory SearchIndex.fromMap(Json d) {
    final stores = d.child('stores');
    return SearchIndex({
      for (final id in stores.keys)
        id: (
          name: stores.child(id).str('name'),
          products: stores.child(id).child('products').values.whereType<String>().toList(),
        ),
    });
  }

  final Map<String, ({String name, List<String> products})> _stores;

  List<SearchHit> find(String query, {int limit = 40}) {
    final words = normalizeArabic(query).split(' ').where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return const [];
    bool matches(String text) {
      final t = normalizeArabic(text);
      return words.every(t.contains);
    }

    final stores = <SearchHit>[];
    final products = <SearchHit>[];
    for (final MapEntry(key: id, value: store) in _stores.entries) {
      if (matches(store.name)) stores.add(SearchHit(storeId: id, storeName: store.name));
      for (final p in store.products) {
        if (matches(p)) products.add(SearchHit(storeId: id, storeName: store.name, product: p));
      }
    }
    return [...stores, ...products].take(limit).toList();
  }
}

/// أحمد/احمد and قهوة/قهوه are the same word to a person typing quickly.
String normalizeArabic(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// A discounted product together with its store.
class Offer {
  const Offer(this.store, this.product);

  final Store store;
  final Product product;
}
