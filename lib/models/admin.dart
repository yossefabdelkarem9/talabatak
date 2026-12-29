import 'account.dart';
import 'parse.dart';

class DriverInfo {
  const DriverInfo({
    required this.id,
    this.name = '',
    this.phone = '',
    this.isActive = false,
    this.isOnline = false,
    this.activeOrderId,
    this.rating = 0,
    this.reviewsCount = 0,
  });

  factory DriverInfo.fromMap(String id, Json d) => DriverInfo(
    id: id,
    name: d.str('name'),
    phone: d.str('phone'),
    isActive: d.flag('isActive'),
    isOnline: d.flag('isOnline'),
    activeOrderId: d.strOrNull('activeOrderId'),
    rating: d.number('rating'),
    reviewsCount: d.integer('reviewsCount'),
  );

  final String id;
  final String name;
  final String phone;
  final bool isActive;
  final bool isOnline;
  final String? activeOrderId;
  final double rating;
  final int reviewsCount;
}

/// Platform totals of one day, or of several added together.
class DayStats {
  const DayStats({
    this.placed = 0,
    this.orders = 0,
    this.failed = 0,
    this.failedSales = 0,
    this.failedBy = const {},
    this.sales = 0,
    this.deliveryFees = 0,
    this.commission = 0,
    this.platform = 0,
    this.minutes = 0,
    this.paidIn = 0,
    this.paidOut = 0,
    this.hours = const [],
    this.stores = const {},
    this.drivers = const {},
  });

  factory DayStats.fromMap(Json d) {
    final failedBy = d.child('failedBy');
    return DayStats(
      placed: d.integer('placed'),
      orders: d.integer('orders'),
      failed: d.integer('failed'),
      failedSales: d.number('failedSales'),
      failedBy: {for (final k in failedBy.keys) k: failedBy.integer(k)},
      sales: d.number('sales'),
      deliveryFees: d.number('deliveryFees'),
      commission: d.number('commission'),
      platform: d.number('platform'),
      minutes: d.integer('minutes'),
      paidIn: d.number('paidIn'),
      paidOut: d.number('paidOut'),
      hours: parseHours(d.child('hours')),
      stores: parseTallies(d.child('stores'), 'orders'),
      drivers: parseTallies(d.child('drivers'), 'orders'),
    );
  }

  DayStats operator +(DayStats o) => DayStats(
    placed: placed + o.placed,
    orders: orders + o.orders,
    failed: failed + o.failed,
    failedSales: failedSales + o.failedSales,
    failedBy: {
      for (final k in {...failedBy.keys, ...o.failedBy.keys}) k: (failedBy[k] ?? 0) + (o.failedBy[k] ?? 0),
    },
    sales: sales + o.sales,
    deliveryFees: deliveryFees + o.deliveryFees,
    commission: commission + o.commission,
    platform: platform + o.platform,
    minutes: minutes + o.minutes,
    paidIn: paidIn + o.paidIn,
    paidOut: paidOut + o.paidOut,
    hours: addHours(hours, o.hours),
    stores: addTallies(stores, o.stores),
    drivers: addTallies(drivers, o.drivers),
  );

  /// Orders customers made.
  final int placed;

  /// Orders delivered.
  final int orders;

  /// Orders cancelled or refused by every store, and what they were worth.
  final int failed;
  final double failedSales;

  /// Who ended them: customer, store or admin.
  final Map<String, int> failedBy;
  final double sales;
  final double deliveryFees;
  final double commission;

  /// What the platform keeps: commission and its share of the delivery fees.
  final double platform;

  /// From order to delivery, all delivered orders together.
  final int minutes;
  final double paidIn;
  final double paidOut;
  final List<int> hours;
  final Map<String, Tally> stores;
  final Map<String, Tally> drivers;

  double get driverPay => drivers.values.fold(0, (sum, d) => sum + d.amount);

  /// Cash customers paid.
  double get collected => sales + deliveryFees;
  double get averageOrder => orders == 0 ? 0 : sales / orders;
  int get averageMinutes => orders == 0 ? 0 : (minutes / orders).round();
  int get failedPercent => orders + failed == 0 ? 0 : (failed * 100 / (orders + failed)).round();
}

/// A store or a driver needs the admin's help with an order.
class Problem {
  const Problem({
    required this.id,
    required this.orderId,
    required this.code,
    required this.name,
    required this.phone,
    required this.text,
    this.createdAt,
  });

  factory Problem.fromMap(String id, Json d) => Problem(
    id: id,
    orderId: d.str('orderId'),
    code: d.str('code'),
    name: d.str('name'),
    phone: d.str('phone'),
    text: d.str('text'),
    createdAt: d.date('createdAt'),
  );

  final String id;
  final String orderId;
  final String code;

  /// Who reported it.
  final String name;
  final String phone;
  final String text;
  final DateTime? createdAt;
}

class AuditEntry {
  const AuditEntry({required this.actorName, required this.action, required this.details, this.createdAt});

  factory AuditEntry.fromMap(Json d) => AuditEntry(
    actorName: d.str('actorName'),
    action: d.str('action'),
    details: d.child('details'),
    createdAt: d.date('createdAt'),
  );

  final String actorName;
  final String action;
  final Json details;
  final DateTime? createdAt;

  String get label => switch (action) {
    'staff.create.merchant' => 'أضاف متجرًا',
    'staff.create.driver' => 'أضاف سائقًا',
    'staff.create.admin' => 'أضاف مديرًا',
    'staff.update' => 'عدّل بيانات حساب',
    'user.block' => 'أوقف حسابًا',
    'user.unblock' => 'أعاد تفعيل حساب',
    'config.save' => 'عدّل إعدادات التطبيق',
    'payment.in' => 'سجّل استلام مبلغ',
    'payment.out' => 'سجّل دفع مبلغ',
    'order.cancel' => 'ألغى طلبًا',
    'order.unassign' => 'سحب طلبًا من سائق',
    'order.assign' => 'أسند طلبًا لسائق',
    _ => action,
  };
}
