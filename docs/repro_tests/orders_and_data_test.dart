// Each test asserts the CORRECT behaviour: a failure means the bug still exists.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dartz/dartz.dart' hide State;
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:talabatak_customer/core/di/service_locator.dart';
import 'package:talabatak_customer/data/models/menu_item_model.dart';
import 'package:talabatak_customer/data/repositories/auth_repository_impl.dart';
import 'package:talabatak_customer/data/repositories/firestore_order_repository.dart';
import 'package:talabatak_customer/data/services/auth_service.dart';
import 'package:talabatak_customer/data/services/firestore_service.dart';
import 'package:talabatak_customer/domain/entities/cart_item_entity.dart';
import 'package:talabatak_customer/domain/entities/order_entity.dart';
import 'package:talabatak_customer/presentation/providers/address_provider.dart';
import 'package:talabatak_customer/presentation/providers/cart_provider.dart';
import 'package:talabatak_customer/presentation/screens/address/map_picker_screen.dart';
import 'package:talabatak_customer/core/errors/failures.dart';
import 'package:talabatak_customer/domain/repositories/order_repository.dart';
import 'harness.dart';

class FailingOrders implements OrderRepository {
  @override
  Future<Either<Failure, OrderEntity>> createOrder(OrderEntity o) async =>
      Left(FirestoreFailure.unknown());
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeAuthService implements AuthService {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FailingFs extends FakeFirebaseFirestore {
  @override
  WriteBatch batch() =>
      throw FirebaseException(plugin: 'x', code: 'permission-denied');
}

OrderEntity order(List<CartItemEntity> items) => OrderEntity(
  id: '',
  userId: 'u1',
  restaurantId: 'MULTI_MERCHANT',
  restaurantName: 'Multiple Merchants',
  addressId: 'a1',
  addressText: 'شارع 1',
  items: items,
  subtotal: 20,
  deliveryFee: 15,
  taxes: 0,
  total: 35,
  status: OrderStatus.orderReceived,
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);
const item = CartItemEntity(
  menuItemId: 'p1',
  merchantId: 'm1',
  name: 'x',
  unitPrice: 20,
  quantity: 1,
);

void main() {
  test('B-22 sub_order carries store name + coordinates', () async {
    db = FakeFirebaseFirestore();
    await merchant('m1', 'مطعم واحد');
    await FirestoreOrderRepository(firestore: db).createOrder(order([item]));
    final s = (await db.collection('sub_orders').get()).docs.first.data();
    debugPrint(
      'SUB name=${s['merchantName']} lat=${s['merchantLat']} fee=${s['deliveryFee']}',
    );
    expect(s['merchantName'], 'مطعم واحد');
  });
  test('B-05 customer cancel reaches the merchant', () async {
    db = FakeFirebaseFirestore();
    final r = FirestoreOrderRepository(firestore: db);
    final o = (await r.createOrder(order([item]))).getOrElse(() => throw 'x');
    await r.cancelOrder(o.id);
    expect(
      (await db.collection('sub_orders').get()).docs.first['status'],
      'cancelled',
    );
  });
  test('B-05 delivered order cannot be cancelled', () async {
    db = FakeFirebaseFirestore();
    final r = FirestoreOrderRepository(firestore: db);
    final o = (await r.createOrder(order([item]))).getOrElse(() => throw 'x');
    await db.collection('orders').doc(o.id).update({'status': 'delivered'});
    await r.cancelOrder(o.id);
    expect(
      (await db.collection('orders').doc(o.id).get())['status'],
      'delivered',
    );
  });
  test('B-03 profile edit keeps email verified', () async {
    db = FakeFirebaseFirestore();
    await db.collection('users').doc('u1').set({
      'name': 'قديم',
      'email': 'a@b.com',
      'role': 'customer',
      'isActive': true,
    });
    final repo = AuthRepositoryImpl(
      authService: FakeAuthService(),
      firestoreService: FirestoreService(firestore: db),
    );
    final u = (await repo.updateProfile(
      uid: 'u1',
      name: 'أحمد',
    )).getOrElse(() => throw 'x');
    expect(u.needsEmailVerification, isFalse);
  });
  test('B-25 removing a discount takes effect', () async {
    db = FakeFirebaseFirestore();
    final ref = db
        .collection('merchants')
        .doc('m1')
        .collection('products')
        .doc('p1');
    await ref.set({
      'name': 'x',
      'price': 20.0,
      'discountPrice': 10.0,
      'category': 'old',
      'images': ['old.png'],
    });
    final edited = MenuItemModel(
      id: 'p1',
      restaurantId: 'm1',
      categoryId: 'new',
      name: 'x',
      price: 20,
      isAvailable: true,
      sortOrder: 0,
      imageUrl: 'new.png',
    );
    await ref.set(edited.toFirestore(), SetOptions(merge: true));
    final back = MenuItemModel.fromFirestore(
      (await ref.get()).data()!,
      'p1',
      'm1',
    );
    debugPrint(
      'EDIT discount=${back.discountPrice} cat=${back.categoryId} img=${back.imageUrl}',
    );
    expect(
      [back.discountPrice, back.categoryId, back.imageUrl],
      [null, 'new', 'new.png'],
    );
  });
  testWidgets('B-23 checkout failure tells the user', (t) async {
    await boot(
      t,
      restored: user,
      seed: () async {
        await merchant('m1', 'مطعم');
        await db
            .collection('users')
            .doc('u1')
            .collection('addresses')
            .doc('a1')
            .set({
              'userId': 'u1',
              'label': 'المنزل',
              'addressLine1': 'شارع 1',
              'latitude': 30.0,
              'longitude': 31.0,
              'isDefault': true,
              'createdAt': Timestamp.now(),
            });
      },
      orders: FailingOrders(),
    );
    sl<AddressProvider>().initialize('u1');
    await sl<CartProvider>().addItem(item: item, merchantName: 'مطعم');

    app.router.push('/checkout');
    await settle(t);
    expect(sl<AddressProvider>().defaultAddress, isNotNull);
    await t.tap(find.text('تأكيد الطلب'));
    await settle(t);
    debugPrint('LOC ${loc()} snack=${find.byType(SnackBar).evaluate().length}');
    expect(find.byType(SnackBar), findsOneWidget);
  });
  testWidgets('B-06 dragging the map changes the picked location', (t) async {
    await boot(t, restored: user);
    MapPickerResult? res;
    app.router
        .push<MapPickerResult>(
          '/addresses/map-picker',
          extra: {'latitude': 30.0, 'longitude': 31.0},
        )
        .then((v) => res = v);
    await settle(t);
    debugPrint('LOC ${loc()} map=${find.byType(FlutterMap).evaluate().length}');
    final before = MapCamera.of(t.element(find.byType(TileLayer))).center;
    await t.drag(find.byType(FlutterMap), const Offset(-150, 150));
    await settle(t);
    debugPrint(
      'CAMERA $before -> ${MapCamera.of(t.element(find.byType(TileLayer))).center}',
    );
    await t.tap(find.text('تأكيد الموقع'));
    await settle(t);
    debugPrint('PICK ${res?.latitude},${res?.longitude}');
    expect(res!.longitude, isNot(31.0));
  });
}
