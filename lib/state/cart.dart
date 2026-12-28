import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../data/catalog_repository.dart';
import '../models/app_config.dart';
import '../models/cart.dart';
import '../models/catalog.dart';
import '../models/parse.dart';

/// The customer's cart, saved on the phone separately for each account.
class Cart extends ChangeNotifier {
  Cart(this._prefs, this._catalog);

  final SharedPreferences _prefs;
  final CatalogRepository _catalog;

  String? _uid;
  List<CartLine> _lines = [];
  AppConfig _config = const AppConfig();

  List<CartLine> get lines => List.unmodifiable(_lines);
  List<CartGroup> get groups => groupByStore(_lines);
  bool get isEmpty => _lines.isEmpty;
  int get count => _lines.fold(0, (sum, l) => sum + l.quantity);
  int get storeCount => _lines.map((l) => l.storeId).toSet().length;

  double get subtotal => roundMoney(_lines.fold(0.0, (sum, l) => sum + l.total));
  double get deliveryFee => _config.deliveryFee(storeCount);
  double get total => roundMoney(subtotal + deliveryFee);
  AppConfig get config => _config;

  /// Every store has reached its minimum order.
  bool get canCheckout => !isEmpty && groups.every((g) => g.missing == 0);

  set config(AppConfig value) {
    _config = value;
    notifyListeners();
  }

  /// Switches to the cart of [uid]; null after signing out.
  void bind(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _lines = _read();
    notifyListeners();
  }

  int quantityOf(String storeId, String productId) =>
      _lines.where((l) => l.storeId == storeId && l.productId == productId).fold(0, (s, l) => s + l.quantity);

  /// Adds to the cart. Returns an Arabic message when it is not possible.
  String? add(Store store, Product product, {int quantity = 1, String notes = ''}) {
    if (!store.isOpen) return '${store.name} مغلق الآن';
    if (!product.isAvailable) return '${product.name} غير متاح الآن';
    final i = _lines.indexWhere((l) => l.storeId == store.id && l.productId == product.id);
    if (i < 0) {
      final isNewStore = _lines.every((l) => l.storeId != store.id);
      if (isNewStore && storeCount >= _config.maxStoresPerOrder) {
        return 'الحد الأقصى ${storesCount(_config.maxStoresPerOrder)} في الطلب الواحد';
      }
      _lines = [..._lines, CartLine.of(store, product, quantity: quantity, notes: notes)];
    } else {
      final total = _lines[i].quantity + quantity;
      if (total > CartLine.maxQuantity) return 'الحد الأقصى ${CartLine.maxQuantity} من الصنف الواحد';
      _lines = [..._lines]..[i] =
          CartLine.of(store, product, quantity: total, notes: notes.isEmpty ? _lines[i].notes : notes);
    }
    _save();
    return null;
  }

  /// Zero removes the line.
  void setQuantity(String key, int quantity) {
    _lines = quantity <= 0
        ? _lines.where((l) => l.key != key).toList()
        : [for (final l in _lines) l.key == key ? l.copyWith(quantity: quantity.clamp(1, CartLine.maxQuantity)) : l];
    _save();
  }

  void clear() {
    _lines = [];
    _save();
  }

  /// Compares the cart with the stores' current menus: updates prices, drops
  /// what is no longer sold and returns what changed, in Arabic.
  Future<List<String>> refresh() async {
    final changes = <String>[];
    final fresh = <String, CartLine?>{};
    await Future.wait([
      for (final group in groups)
        () async {
          final store = await _catalog.readStore(group.storeId);
          final products = await _catalog.readProducts(group.storeId, group.lines.map((l) => l.productId));
          final closed = store == null || !store.isOpen;
          if (closed) changes.add('${group.storeName} مغلق الآن، وتم حذف أصنافه من السلة');
          for (final line in group.lines) {
            final p = products[line.productId];
            if (closed || p == null || !p.isAvailable) {
              if (!closed) changes.add('${line.name} لم يعد متاحًا');
              fresh[line.key] = null;
              continue;
            }
            if (p.unitPrice != line.price) changes.add('سعر ${p.name} أصبح ${money(p.unitPrice)}');
            fresh[line.key] = CartLine.of(store, p, quantity: line.quantity, notes: line.notes);
          }
        }(),
    ]);
    // Apply onto the cart as it is now; the person may have edited meanwhile.
    _lines = [
      for (final l in _lines)
        if (!fresh.containsKey(l.key)) l else ?fresh[l.key]?.copyWith(quantity: l.quantity),
    ];
    _save();
    return changes;
  }

  String get _key => 'cart_$_uid';

  List<CartLine> _read() {
    if (_uid == null) return [];
    try {
      final saved = jsonDecode(_prefs.getString(_key) ?? '[]') as List;
      return saved
          .map((e) => CartLine.fromJson(asJson(e)))
          .where((l) => l.storeId.isNotEmpty && l.productId.isNotEmpty && l.quantity > 0)
          .toList();
    } catch (_) {
      return []; // unreadable data is not worth crashing for
    }
  }

  void _save() {
    notifyListeners();
    if (_uid == null) return;
    if (_lines.isEmpty) {
      _prefs.remove(_key);
    } else {
      _prefs.setString(_key, jsonEncode([for (final l in _lines) l.toJson()]));
    }
  }
}
