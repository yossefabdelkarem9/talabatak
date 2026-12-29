import 'catalog.dart';
import 'parse.dart';

/// Same names as the server's statuses (functions/src/domain.js).
enum OrderStatus {
  received('بانتظار موافقة المتاجر'),
  preparing('جاري التجهيز'),
  ready('جاهز للاستلام'),
  onTheWay('السائق في الطريق إليك'),
  arrived('السائق وصل'),
  delivered('تم التسليم'),
  cancelled('ملغي'),
  rejected('اعتذرت المتاجر');

  const OrderStatus(this.label);
  final String label;

  bool get isFinished => index >= delivered.index;
  bool get isFailed => index >= cancelled.index;

  static OrderStatus parse(Object? value) =>
      OrderStatus.values.firstWhere((s) => s.name == value, orElse: () => OrderStatus.received);
}

enum StoreStatus {
  received('بانتظار الموافقة'),
  preparing('جاري التجهيز'),
  ready('جاهز'),
  pickedUp('استلمه السائق'),
  rejected('اعتذر المتجر'),
  cancelled('ملغي');

  const StoreStatus(this.label);
  final String label;

  bool get isLive => index <= pickedUp.index;

  static StoreStatus parse(Object? value) =>
      StoreStatus.values.firstWhere((s) => s.name == value, orElse: () => StoreStatus.received);
}

class OrderItem {
  const OrderItem({
    required this.name,
    required this.price,
    required this.quantity,
    this.productId = '',
    this.options = const [],
    this.selection = const [],
    this.notes = '',
    this.replaces = '',
  });

  factory OrderItem.fromMap(Json d) => OrderItem(
    name: d.str('name'),
    price: d.number('price'),
    quantity: d.integer('quantity'),
    productId: d.str('productId'),
    options: d.strings('options'),
    selection: parseSelection(d.maps('selection')),
    notes: d.str('notes'),
    replaces: d.str('replaces'),
  );

  final String productId;

  /// Names of the chosen size and extras, already inside [price].
  final List<String> options;
  final List<Selection> selection;
  final String name;
  final double price;
  final int quantity;
  final String notes;

  /// Name of the missing item this one took the place of.
  final String replaces;

  double get total => price * quantity;
}

/// One line the store wants to change.
class ItemChange {
  const ItemChange({
    required this.action,
    required this.name,
    required this.was,
    this.quantity = 0,
    this.item,
  });

  factory ItemChange.fromMap(Json d) => ItemChange(
    action: d.str('action'),
    name: d.str('name'),
    was: d.integer('was'),
    quantity: d.integer('quantity'),
    item: d['item'] is Map ? OrderItem.fromMap(d.child('item')) : null,
  );

  /// remove, quantity or replace.
  final String action;
  final String name;

  /// Quantity ordered.
  final int was;
  final int quantity;

  /// The substitute.
  final OrderItem? item;
}

/// A change waiting for the customer's yes or no.
class OrderChange {
  const OrderChange({
    required this.id,
    required this.changes,
    required this.subtotal,
    this.note = '',
    this.createdAt,
  });

  static OrderChange? parse(Json d) => d.isEmpty
      ? null
      : OrderChange(
          id: d.str('id'),
          changes: d.maps('changes').map(ItemChange.fromMap).toList(),
          subtotal: d.number('subtotal'),
          note: d.str('note'),
          createdAt: d.date('createdAt'),
        );

  final String id;
  final List<ItemChange> changes;

  /// The store's part of the order after the change.
  final double subtotal;
  final String note;
  final DateTime? createdAt;
}

/// One store's part of an order, and one pickup stop for the driver.
class OrderStore {
  const OrderStore({
    required this.id,
    required this.name,
    required this.status,
    this.phone = '',
    this.address = '',
    this.latitude = 0,
    this.longitude = 0,
    this.subtotal = 0,
    this.items = const [],
    this.rejection = '',
    this.change,
    this.readyAt,
  });

  factory OrderStore.fromMap(String id, Json d, {String rejection = '', OrderChange? change}) => OrderStore(
    id: id,
    name: d.str('name'),
    status: StoreStatus.parse(d['status']),
    phone: d.str('phone'),
    address: d.str('address'),
    latitude: d.number('lat'),
    longitude: d.number('lng'),
    subtotal: d.number('subtotal'),
    items: d.maps('items').map(OrderItem.fromMap).toList(),
    rejection: rejection,
    change: change,
    readyAt: d.date('readyAt'),
  );

  final String id;
  final String name;
  final StoreStatus status;
  final String phone;
  final String address;
  final double latitude;
  final double longitude;
  final double subtotal;
  final List<OrderItem> items;
  final String rejection;

  /// Waiting for the customer's answer.
  final OrderChange? change;

  /// When the store said it would be ready.
  final DateTime? readyAt;
}

class Order {
  const Order({
    required this.id,
    required this.code,
    required this.status,
    required this.stores,
    this.userId = '',
    this.customerName = '',
    this.subtotal = 0,
    this.deliveryFee = 0,
    this.total = 0,
    this.note = '',
    this.active = true,
    this.openToDrivers = false,
    this.driverId,
    this.driverName = '',
    this.driverPhone = '',
    this.area = '',
    this.dropoffLat = 0,
    this.dropoffLng = 0,
    this.times = const {},
    this.cancelReason = '',
    this.createdAt,
    this.isRated = false,
    this.removeMissing = false,
  });

  factory Order.fromMap(String id, Json d) {
    final stores = d.child('stores');
    final rejections = d.child('rejections');
    final changes = d.child('changes');
    final times = d.child('times');
    final dropoff = d.child('dropoffArea');
    // `merchantIds` keeps the customer's order; map keys have none.
    final ids = d.strings('merchantIds');
    return Order(
      id: id,
      code: d.str('code'),
      status: OrderStatus.parse(d['status']),
      userId: d.str('userId'),
      customerName: d.str('customerName'),
      stores: [
        for (final m in ids)
          if (stores[m] is Map)
            OrderStore.fromMap(
              m,
              asJson(stores[m]),
              rejection: rejections.str(m),
              change: OrderChange.parse(changes.child(m)),
            ),
      ],
      subtotal: d.number('subtotal'),
      deliveryFee: d.number('deliveryFee'),
      total: d.number('total'),
      note: d.str('note'),
      active: d.flag('active'),
      openToDrivers: d.flag('openToDrivers'),
      driverId: d.strOrNull('driverId'),
      driverName: d.str('driverName'),
      driverPhone: d.str('driverPhone'),
      area: d.str('area'),
      dropoffLat: dropoff.number('lat'),
      dropoffLng: dropoff.number('lng'),
      times: {
        for (final e in times.entries)
          if (asDate(e.value) != null) e.key: asDate(e.value)!,
      },
      cancelReason: d.str('cancelReason'),
      createdAt: d.date('createdAt'),
      isRated: d['rating'] is Map,
      removeMissing: d.str('ifMissing') == 'remove',
    );
  }

  final String id;
  final String code;
  final OrderStatus status;
  final List<OrderStore> stores;
  final String userId;
  final String customerName;
  final double subtotal;
  final double deliveryFee;
  final double total;
  final String note;
  final bool active;
  final bool openToDrivers;
  final String? driverId;
  final String driverName;
  final String driverPhone;
  final String area;
  final double dropoffLat;
  final double dropoffLng;
  final Map<String, DateTime> times;
  final String cancelReason;
  final DateTime? createdAt;
  final bool isRated;

  /// The customer said: remove what is missing without asking me.
  final bool removeMissing;

  /// Stores that proposed a change and wait for the customer.
  List<OrderStore> get waitingForCustomer =>
      active ? stores.where((s) => s.change != null).toList() : const [];

  List<OrderStore> get liveStores => stores.where((s) => s.status.isLive).toList();

  /// The driver's position is shared only from the last pickup to delivery.
  bool get isTracked => status == OrderStatus.onTheWay || status == OrderStatus.arrived;

  bool get canCancel => active && status == OrderStatus.received;
  bool get canRate => status == OrderStatus.delivered && !isRated;

  /// Something is stuck and the admin should look: a store or the customer has
  /// not answered for 5 minutes, no driver took the order for 10, or a store is
  /// 10 minutes later than it promised.
  String? delayAt(DateTime now) {
    int since(DateTime? t) => t == null ? 0 : now.difference(t).inMinutes;
    if (!active) return null;
    for (final s in waitingForCustomer) {
      final minutes = since(s.change!.createdAt);
      if (minutes >= 5) return 'العميل لم يرد على تعديل ${s.name} منذ $minutes دقيقة';
    }
    final silent = stores.where((s) => s.status == StoreStatus.received && s.change == null);
    if (silent.isNotEmpty && since(createdAt) >= 5) {
      return '${silent.map((s) => s.name).join('، ')} بدون رد منذ ${since(createdAt)} دقيقة';
    }
    if (openToDrivers && since(times['preparing']) >= 10) {
      return 'بدون سائق منذ ${since(times['preparing'])} دقيقة';
    }
    for (final s in stores.where((s) => s.status == StoreStatus.preparing)) {
      if (since(s.readyAt) >= 10) return '${s.name} متأخر ${since(s.readyAt)} دقيقة عن موعده';
    }
    return null;
  }
}

/// Private delivery details, readable only by the customer, the assigned
/// driver and the admin.
class OrderContact {
  const OrderContact({
    required this.name,
    required this.phone,
    required this.address,
    required this.instructions,
    required this.latitude,
    required this.longitude,
  });

  factory OrderContact.fromMap(Json d) => OrderContact(
    name: d.str('name'),
    phone: d.str('phone'),
    address: d.str('address'),
    instructions: d.str('instructions'),
    latitude: d.number('lat'),
    longitude: d.number('lng'),
  );

  final String name;
  final String phone;
  final String address;
  final String instructions;
  final double latitude;
  final double longitude;
}

/// What a store sees of an order: only its own items.
class StoreOrder {
  const StoreOrder({
    required this.orderId,
    required this.code,
    required this.customerName,
    required this.status,
    required this.items,
    required this.subtotal,
    this.note = '',
    this.driverName = '',
    this.delivered = false,
    this.createdAt,
    this.change,
    this.readyAt,
    this.removeMissing = false,
  });

  factory StoreOrder.fromMap(Json d) => StoreOrder(
    orderId: d.str('orderId'),
    code: d.str('code'),
    customerName: d.str('customerName'),
    status: StoreStatus.parse(d['status']),
    items: d.maps('items').map(OrderItem.fromMap).toList(),
    subtotal: d.number('subtotal'),
    note: d.str('note'),
    driverName: d.str('driverName'),
    delivered: d.flag('delivered'),
    createdAt: d.date('createdAt'),
    change: OrderChange.parse(d.child('change')),
    readyAt: d.date('readyAt'),
    removeMissing: d.str('ifMissing') == 'remove',
  );

  final String orderId;
  final String code;
  final String customerName;
  final StoreStatus status;
  final List<OrderItem> items;
  final double subtotal;
  final String note;
  final String driverName;
  final bool delivered;
  final DateTime? createdAt;
  final OrderChange? change;
  final DateTime? readyAt;

  /// Removing a missing item needs no answer from this customer.
  final bool removeMissing;

  /// Items may still be changed.
  bool get canChange => change == null && (status == StoreStatus.received || status == StoreStatus.preparing);
}
