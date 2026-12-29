import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import '../core/errors.dart';
import '../models/admin.dart';
import '../models/cart.dart';
import '../models/order.dart';
import '../models/parse.dart';
import 'backend.dart';

enum MerchantAction { accept, ready, reject }

/// Reading orders is live from Firestore; every change is a server function.
class OrderRepository {
  OrderRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final Backend _backend;

  CollectionReference<Json> get _orders => _db.collection('orders');

  String newOrderId() => newId(_db);

  Stream<Order?> watch(String id) => _orders.doc(id).watch(Order.fromMap);

  Stream<OrderContact?> watchContact(String id) =>
      _db.doc('orders/$id/private/contact').watch((_, d) => OrderContact.fromMap(d));

  // ── Customer ──

  Stream<List<Order>> watchMine(String uid, {int limit = 30}) => _orders
      .where('userId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .watch(Order.fromMap);

  /// [orderId] is made once per checkout, so tapping again after a lost
  /// connection can never create a second order.
  Future<void> create({
    required String orderId,
    required String addressId,
    required List<CartLine> lines,
    required double expectedTotal,
    String note = '',
    bool removeMissing = false,
  }) => _backend.call('createOrder', {
    'orderId': orderId,
    'addressId': addressId,
    'expectedTotal': expectedTotal,
    'note': note,
    'ifMissing': removeMissing ? 'remove' : 'ask',
    'items': [
      for (final l in lines)
        {
          'merchantId': l.storeId,
          'productId': l.productId,
          'quantity': l.quantity,
          'notes': l.notes,
          'options': [
            for (final s in l.selection) {'group': s.group, 'choice': s.choice},
          ],
        },
    ],
  });

  Future<void> cancel(String orderId) => _backend.call('cancelOrder', {'orderId': orderId});

  /// The customer's yes or no to a change the store proposed.
  Future<void> answerChange(String orderId, String storeId, String changeId, {required bool accept}) =>
      _backend.call('answerChange', {
        'orderId': orderId,
        'merchantId': storeId,
        'changeId': changeId,
        'accept': accept,
      });

  /// Stars from 1 to 5, once per order. The comment is private.
  Future<void> rate(String orderId, {required Map<String, int> stores, int? driver, String comment = ''}) =>
      _backend.call('rateOrder', {
        'orderId': orderId,
        'stores': stores,
        'driver': ?driver,
        'comment': comment,
      });

  // ── Store ──

  Stream<List<StoreOrder>> watchStoreActive(String storeId) => _db
      .collection('sub_orders')
      .where('merchantId', isEqualTo: storeId)
      .where('active', isEqualTo: true)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .watch((_, d) => StoreOrder.fromMap(d));

  Pager<StoreOrder> storeHistory(String storeId) => Pager(
    _db
        .collection('sub_orders')
        .where('merchantId', isEqualTo: storeId)
        .where('active', isEqualTo: false)
        .orderBy('createdAt', descending: true),
    (_, d) => StoreOrder.fromMap(d),
  );

  /// [minutes]: how long the store needs, when accepting.
  Future<void> storeAction(String orderId, MerchantAction action, {String? reason, int? minutes}) =>
      _backend.call('merchantOrderAction', {
        'orderId': orderId,
        'action': action.name,
        'reason': ?reason,
        'minutes': ?minutes,
      });

  Future<void> delay(String orderId, int minutes) =>
      _backend.call('merchantDelay', {'orderId': orderId, 'minutes': minutes});

  /// [changeId] is made once per form, so a retry never proposes twice.
  Future<void> proposeChange(
    String orderId, {
    required String changeId,
    required List<Json> changes,
    required bool soldOut,
    String note = '',
  }) => _backend.call('proposeChange', {
    'orderId': orderId,
    'changeId': changeId,
    'changes': changes,
    'soldOut': soldOut,
    'note': note,
  });

  Future<void> withdrawChange(String orderId) => _backend.call('withdrawChange', {'orderId': orderId});

  /// A store or a driver asks the admin for help with an order.
  Future<void> reportProblem(String orderId, String text) =>
      _backend.call('reportProblem', {'orderId': orderId, 'text': text});

  // ── Driver ──

  Stream<DriverInfo?> watchDriver(String uid) => _db.doc('drivers/$uid').watch(DriverInfo.fromMap);

  Future<void> setOnline(String uid, bool online) =>
      guard(() => _db.doc('drivers/$uid').update({'isOnline': online}));

  Stream<List<Order>> watchOffers() =>
      _orders.where('openToDrivers', isEqualTo: true).orderBy('createdAt').limit(30).watch(Order.fromMap);

  Pager<Order> driverHistory(String uid) => Pager(
    _orders
        .where('driverId', isEqualTo: uid)
        .where('status', isEqualTo: OrderStatus.delivered.name)
        .orderBy('createdAt', descending: true),
    Order.fromMap,
  );

  Future<void> accept(String orderId) => _backend.call('acceptDelivery', {'orderId': orderId});
  Future<void> release(String orderId) => _backend.call('releaseDelivery', {'orderId': orderId});
  Future<void> pickUp(String orderId, String storeId) =>
      _backend.call('pickUpFromStore', {'orderId': orderId, 'merchantId': storeId});
  Future<void> arrived(String orderId) => _backend.call('driverArrived', {'orderId': orderId});
  Future<void> complete(String orderId) => _backend.call('completeDelivery', {'orderId': orderId});

  // ── Admin ──

  Stream<List<Problem>> watchProblems() =>
      _db.collection('problems').where('open', isEqualTo: true).limit(50).watch(Problem.fromMap);

  Future<void> resolveProblem(String id) => _backend.call('adminResolveProblem', {'problemId': id});

  Stream<List<Order>> watchAllActive() => _orders
      .where('active', isEqualTo: true)
      .orderBy('createdAt', descending: true)
      .limit(100)
      .watch(Order.fromMap);

  Pager<Order> finished() =>
      Pager(_orders.where('active', isEqualTo: false).orderBy('createdAt', descending: true), Order.fromMap);

  Future<void> adminCancel(String orderId, String reason) =>
      _backend.call('adminOrderAction', {'orderId': orderId, 'action': 'cancel', 'reason': reason});
  Future<void> adminUnassign(String orderId) =>
      _backend.call('adminOrderAction', {'orderId': orderId, 'action': 'unassign'});
  Future<void> adminAssign(String orderId, String driverId) =>
      _backend.call('adminOrderAction', {'orderId': orderId, 'action': 'assign', 'driverId': driverId});
}
