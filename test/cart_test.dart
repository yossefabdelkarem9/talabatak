import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talabatak_customer/data/catalog_repository.dart';
import 'package:talabatak_customer/models/catalog.dart';
import 'package:talabatak_customer/models/order.dart';
import 'package:talabatak_customer/state/cart.dart';

import 'fixtures.dart';

void main() {
  late FakeFirebaseFirestore db;
  late SharedPreferences prefs;
  late Cart cart;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = FakeFirebaseFirestore();
    cart = Cart(prefs, CatalogRepository(db))..bind('user1');
  });

  Product p(String id, {double price = 10, List<OptionGroup> options = const []}) =>
      Product(id: id, name: id, price: price, options: options);

  test('same product id in two stores stays two lines, with the fee per store', () {
    for (final s in ['a', 'b', 'c']) {
      expect(cart.add(store(s), p('p1')), isNull);
    }
    cart.add(store('a'), p('p1'));
    expect(cart.lines, hasLength(3));
    expect(cart.quantityOf('a', 'p1'), 2);
    expect(cart.deliveryFee, 25);
    expect(cart.total, 40 + 25);
  });

  test('different choices are different lines; a required choice cannot be skipped', () {
    final pizza = p('pizza', price: 100, options: const [sizes]);
    expect(cart.add(store('a'), pizza), contains('اختر'));
    cart
      ..add(store('a'), pizza, selection: [(group: 'الحجم', choice: 'كبير')])
      ..add(store('a'), pizza, selection: [(group: 'الحجم', choice: 'وسط')])
      ..add(store('a'), pizza, selection: [(group: 'الحجم', choice: 'كبير')]);
    expect(cart.lines.map((l) => (l.quantity, l.price)), [(2, 135.0), (1, 100.0)]);
  });

  test('refuses closed stores, unavailable products and too many stores', () {
    expect(cart.add(store('a', open: false), p('x')), contains('مغلق'));
    expect(
      cart.add(store('a'), const Product(id: 'x', name: 'x', price: 1, isAvailable: false)),
      contains('غير متاح'),
    );
    for (var i = 0; i < 5; i++) {
      expect(cart.add(store('s$i'), p('x')), isNull);
    }
    expect(cart.add(store('s9'), p('x')), contains('الحد الأقصى'));
    expect(cart.add(store('s1'), p('x'), quantity: 1000), contains('الحد الأقصى'));
  });

  test('minimum order blocks checkout until it is reached', () {
    cart.add(store('a', minimum: 30), p('x'));
    expect(cart.canCheckout, isFalse);
    cart.setQuantity(cart.lines.single.key, 3);
    expect(cart.canCheckout, isTrue);
    cart.setQuantity(cart.lines.single.key, 0);
    expect(cart.isEmpty, isTrue);
  });

  test('survives a restart, and each account has its own cart', () {
    cart.add(store('a'), p('pizza', options: const [sizes]), selection: [(group: 'الحجم', choice: 'كبير')]);
    final again = Cart(prefs, CatalogRepository(db))..bind('user1');
    expect(again.lines.single.choices, 'كبير');
    expect(again.lines.single.price, 45);
    again.bind('user2');
    expect(again.isEmpty, isTrue);
  });

  test('refresh reports new prices, removed options and closed stores', () async {
    await seedStore(
      db,
      'a',
      products: {
        'up': {'price': 12},
        'gone': {'isAvailable': false},
        'pizza': {
          'options': [
            {
              'name': 'الحجم',
              'required': true,
              'max': 1,
              'choices': [
                {'name': 'وسط', 'price': 0},
              ],
            },
          ],
        },
      },
    );
    await seedStore(db, 'shut', open: false, products: {'x': {}});
    cart
      ..add(store('a'), p('up'))
      ..add(store('a'), p('gone'))
      ..add(store('a'), p('pizza', options: const [sizes]), selection: [(group: 'الحجم', choice: 'كبير')])
      ..add(store('shut'), p('x'));
    final changes = await cart.refresh();
    expect(changes, hasLength(4));
    expect(cart.lines.single.price, 12);
    expect(await cart.refresh(), isEmpty);
  });

  test('order again uses today\'s prices and says what is missing', () async {
    await seedStore(
      db,
      'a',
      products: {
        'ok': {'price': 20},
      },
    );
    const order = Order(
      code: '1',
      status: OrderStatus.delivered,
      id: 'o',
      stores: [
        OrderStore(
          id: 'a',
          status: StoreStatus.pickedUp,
          name: 'متجر a',
          items: [
            OrderItem(productId: 'ok', name: 'ok', price: 15, quantity: 2),
            OrderItem(productId: 'old', name: 'صنف قديم', price: 15, quantity: 1),
          ],
        ),
      ],
    );
    final problems = await cart.addAgain(order);
    expect(problems.single, contains('صنف قديم'));
    expect((cart.lines.single.quantity, cart.lines.single.price), (2, 20.0));
  });
}
