import '../core/format.dart';
import 'catalog.dart';
import 'parse.dart';

/// One product in the cart. It is identified by store AND product, because
/// product ids are only unique inside their own store.
class CartLine {
  const CartLine({
    required this.storeId,
    required this.storeName,
    required this.productId,
    required this.name,
    required this.price,
    this.imageUrl = '',
    this.quantity = 1,
    this.notes = '',
    this.minimumOrder = 0,
  });

  factory CartLine.of(Store store, Product p, {int quantity = 1, String notes = ''}) => CartLine(
        storeId: store.id,
        storeName: store.name,
        productId: p.id,
        name: p.name,
        price: p.unitPrice,
        imageUrl: p.imageUrl,
        quantity: quantity,
        notes: notes,
        minimumOrder: store.minimumOrder,
      );

  factory CartLine.fromJson(Json d) => CartLine(
        storeId: d.str('storeId'),
        storeName: d.str('storeName'),
        productId: d.str('productId'),
        name: d.str('name'),
        price: d.number('price'),
        imageUrl: d.str('imageUrl'),
        quantity: d.integer('quantity'),
        notes: d.str('notes'),
        minimumOrder: d.number('minimumOrder'),
      );

  static const maxQuantity = 50; // the server's limit

  final String storeId;
  final String storeName;
  final String productId;
  final String name;
  final double price;
  final String imageUrl;
  final int quantity;
  final String notes;
  final double minimumOrder;

  String get key => '$storeId/$productId';
  double get total => roundMoney(price * quantity);

  CartLine copyWith({int? quantity, String? notes}) => CartLine(
        storeId: storeId,
        storeName: storeName,
        productId: productId,
        name: name,
        price: price,
        imageUrl: imageUrl,
        quantity: quantity ?? this.quantity,
        notes: notes ?? this.notes,
        minimumOrder: minimumOrder,
      );

  Json toJson() => {
        'storeId': storeId,
        'storeName': storeName,
        'productId': productId,
        'name': name,
        'price': price,
        'imageUrl': imageUrl,
        'quantity': quantity,
        'notes': notes,
        'minimumOrder': minimumOrder,
      };
}

/// The lines of one store, in the order they were added.
class CartGroup {
  const CartGroup(this.storeId, this.lines);

  final String storeId;
  final List<CartLine> lines;

  String get storeName => lines.first.storeName;
  double get subtotal => roundMoney(lines.fold(0.0, (sum, l) => sum + l.total));

  /// How much is missing to reach the store's minimum order.
  double get missing {
    final gap = lines.first.minimumOrder - subtotal;
    return gap > 0 ? roundMoney(gap) : 0;
  }
}

List<CartGroup> groupByStore(List<CartLine> lines) {
  final groups = <String, List<CartLine>>{};
  for (final l in lines) {
    (groups[l.storeId] ??= []).add(l);
  }
  return [for (final e in groups.entries) CartGroup(e.key, e.value)];
}
