import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/errors.dart';
import '../models/app_config.dart';
import '../models/catalog.dart';
import '../models/parse.dart';
import '../models/search_index.dart';
import 'backend.dart';

/// Categories, stores and products, for customers to browse and for owners to
/// manage. Firestore rules let an owner change only their own store.
class CatalogRepository {
  CatalogRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Json> get _stores => _db.collection('merchants');
  CollectionReference<Json> _products(String storeId) => _stores.doc(storeId).collection('products');

  Stream<AppConfig> watchConfig() =>
      _db.doc('config/app').watch((_, d) => AppConfig.fromMap(d)).map((c) => c ?? const AppConfig());

  // ── Browsing ──

  Stream<List<Category>> watchCategories() => _db
      .collection('categories')
      .where('isActive', isEqualTo: true)
      .orderBy('sortOrder')
      .watch(Category.fromMap);

  Query<Json> get _approved => _stores.where('isApproved', isEqualTo: true);

  /// Open stores first, then the best rated.
  Pager<Store> stores({String? categoryId}) => Pager(
    categoryId == null
        ? _approved.orderBy('isOpen', descending: true).orderBy('rating', descending: true)
        : _approved.where('categoryIds', arrayContains: categoryId).orderBy('isOpen', descending: true),
    Store.fromMap,
  );

  Stream<Store?> watchStore(String id) => _stores.doc(id).watch(Store.fromMap);

  Stream<List<Product>> watchProducts(String storeId) =>
      _products(storeId).orderBy('sortOrder').watch(Product.fromMap);

  /// Current state of the given products, to refresh a saved cart. A product
  /// missing from the result was removed by its store.
  Future<Map<String, Product>> readProducts(String storeId, Iterable<String> ids) => guard(() async {
    final docs = await Future.wait(ids.map((id) => _products(storeId).doc(id).get()));
    return {
      for (final d in docs)
        if (d.data() != null) d.id: Product.fromMap(d.id, d.data()!),
    };
  });

  Future<Store?> readStore(String id) => guard(() async {
    final snap = await _stores.doc(id).get();
    final data = snap.data();
    return data == null ? null : Store.fromMap(id, data);
  });

  Future<SearchIndex> searchIndex() => guard(() async {
    final snap = await _db.doc('search/index').get();
    return SearchIndex.fromMap(snap.data() ?? const {});
  });

  /// A few discounted products from open stores, for the home page.
  Future<List<Offer>> offers() => guard(() async {
    final found = await _db
        .collectionGroup('products')
        .where('discountPrice', isGreaterThan: 0)
        .limit(20)
        .get();
    final ids = {for (final d in found.docs) d.reference.parent.parent!.id};
    final stores = await Future.wait(
      ids.map((id) async {
        try {
          return await readStore(id);
        } on AppException {
          return null; // hidden by the admin
        }
      }),
    );
    final open = {
      for (final s in stores)
        if (s != null && s.isOpen) s.id: s,
    };
    return [
      for (final d in found.docs)
        if (open[d.reference.parent.parent!.id] case final Store store)
          if (Product.fromMap(d.id, d.data()) case final p when p.hasOffer && p.isAvailable) Offer(store, p),
    ];
  });

  /// The customer's favourites, in the order they were added. Stores that the
  /// admin hid are skipped.
  Future<List<Store>> storesById(List<String> ids) async {
    final found = await Future.wait(
      ids.map((id) async {
        try {
          return await readStore(id);
        } on AppException catch (e) {
          if (e.code == 'permission-denied') return null;
          rethrow;
        }
      }),
    );
    return found.nonNulls.toList();
  }

  // ── Owner ──

  /// What customers wrote about the store, newest first.
  Pager<Review> reviews(String storeId) => Pager(
    _stores.doc(storeId).collection('reviews').orderBy('createdAt', descending: true),
    (_, d) => Review.fromMap(d),
  );

  Future<void> updateStore(String id, Json changes) =>
      guard(() => _stores.doc(id).update({...changes, 'updatedAt': FieldValue.serverTimestamp()}));

  Future<void> saveProduct(String storeId, Product p) => guard(() async {
    final ref = p.id.isEmpty ? _products(storeId).doc() : _products(storeId).doc(p.id);
    final data = {
      'name': p.name.trim(),
      'description': p.description.trim(),
      'price': p.price,
      'discountPrice': p.discountPrice,
      'section': p.section,
      'imageUrl': p.imageUrl,
      'isAvailable': p.isAvailable,
      'sortOrder': p.sortOrder,
      'options': [for (final o in p.options) o.toJson()],
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (p.id.isEmpty) {
      await ref.set({...data, 'createdAt': FieldValue.serverTimestamp()});
    } else {
      await ref.update(data);
    }
  });

  Future<void> setAvailable(String storeId, String productId, bool available) => guard(
    () => _products(
      storeId,
    ).doc(productId).update({'isAvailable': available, 'updatedAt': FieldValue.serverTimestamp()}),
  );

  Future<void> deleteProduct(String storeId, String productId) =>
      guard(() => _products(storeId).doc(productId).delete());

  /// Renames a section on the store and on every product inside it, or removes
  /// it when [to] is null (its products stay, without a section).
  Future<void> changeSection(Store store, String from, String? to) => guard(() async {
    final inside = await _products(store.id).where('section', isEqualTo: from).get();
    final batch = _db.batch()
      ..update(_stores.doc(store.id), {
        'sections': [
          for (final s in store.sections)
            if (s != from) s else ?to,
        ],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    for (final d in inside.docs.take(450)) {
      batch.update(d.reference, {'section': to ?? '', 'updatedAt': FieldValue.serverTimestamp()});
    }
    await batch.commit();
  });

  // ── Admin ──

  Stream<List<Category>> watchAllCategories() =>
      _db.collection('categories').orderBy('sortOrder').watch(Category.fromMap);

  Pager<Store> allStores() => Pager(_stores.orderBy('storeName'), Store.fromMap);

  Future<void> saveCategory(Category c) => guard(() async {
    final col = _db.collection('categories');
    await (c.id.isEmpty ? col.doc() : col.doc(c.id)).set({
      'name': c.name.trim(),
      'icon': c.icon.trim(),
      'sortOrder': c.sortOrder,
      'isActive': c.isActive,
    }, SetOptions(merge: true));
  });
}
