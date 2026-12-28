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

/// Platform totals of one day.
class DayStats {
  const DayStats({this.orders = 0, this.sales = 0, this.deliveryFees = 0, this.platform = 0});

  factory DayStats.fromMap(Json d) => DayStats(
    orders: d.integer('orders'),
    sales: d.number('sales'),
    deliveryFees: d.number('deliveryFees'),
    platform: d.number('platform'),
  );

  DayStats operator +(DayStats o) => DayStats(
    orders: orders + o.orders,
    sales: sales + o.sales,
    deliveryFees: deliveryFees + o.deliveryFees,
    platform: platform + o.platform,
  );

  final int orders;
  final double sales;
  final double deliveryFees;
  final double platform;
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
