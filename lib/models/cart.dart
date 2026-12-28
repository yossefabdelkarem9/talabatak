import '../core/format.dart';
import 'catalog.dart';
import 'parse.dart';

/// One product in the cart, with its chosen size and extras. The same product
/// with different choices is a different line.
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
    this.selection = const [],
  });

  factory CartLine.of(
    Store store,
    Product p, {
    int quantity = 1,
    String notes = '',
    List<Selection> selection = const [],
  }) => CartLine(
    storeId: store.id,
    storeName: store.name,
    productId: p.id,
    name: p.name,
    price: roundMoney(p.unitPrice + (p.optionsPrice(selection) ?? 0)),
    imageUrl: p.imageUrl,
    quantity: quantity,
    notes: notes,
    minimumOrder: store.minimumOrder,
    selection: selection,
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
    selection: parseSelection(d.maps('selection')),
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
  final List<Selection> selection;

  String get key {
    final chosen = [for (final s in selection) '${s.group}=${s.choice}']..sort();
    return [storeId, productId, ...chosen].join('/');
  }

  /// "كبير، جبنة زيادة"
  String get choices => selection.map((s) => s.choice).join('، ');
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
    selection: selection,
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
    'selection': [
      for (final s in selection) {'group': s.group, 'choice': s.choice},
    ],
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
