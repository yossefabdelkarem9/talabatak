import '../core/format.dart';
import 'parse.dart';

/// Prices and limits the admin controls (`config/app`). The server applies the
/// same rules again when the order is created; this copy is only for display.
class AppConfig {
  const AppConfig({
    this.baseDeliveryFee = 15,
    this.storesInBaseFee = 2,
    this.extraStoreFee = 10,
    this.commissionPercent = 0,
    this.driverSharePercent = 100,
    this.maxStoresPerOrder = 5,
    this.maxActiveOrdersPerCustomer = 3,
    this.acceptingOrders = true,
    this.closedMessage = '',
    this.supportPhone = '',
    this.minBuild = 0,
  });

  factory AppConfig.fromMap(Json d) {
    const def = AppConfig();
    return AppConfig(
      baseDeliveryFee: d.numberOrNull('baseDeliveryFee') ?? def.baseDeliveryFee,
      storesInBaseFee: d.numberOrNull('storesInBaseFee')?.round() ?? def.storesInBaseFee,
      extraStoreFee: d.numberOrNull('extraStoreFee') ?? def.extraStoreFee,
      commissionPercent: d.numberOrNull('commissionPercent') ?? def.commissionPercent,
      driverSharePercent: d.numberOrNull('driverSharePercent') ?? def.driverSharePercent,
      maxStoresPerOrder: d.numberOrNull('maxStoresPerOrder')?.round() ?? def.maxStoresPerOrder,
      maxActiveOrdersPerCustomer:
          d.numberOrNull('maxActiveOrdersPerCustomer')?.round() ?? def.maxActiveOrdersPerCustomer,
      acceptingOrders: d.flag('acceptingOrders', or: true),
      closedMessage: d.str('closedMessage'),
      supportPhone: d.str('supportPhone'),
      minBuild: d.integer('minBuild'),
    );
  }

  final double baseDeliveryFee;
  final int storesInBaseFee;
  final double extraStoreFee;
  final double commissionPercent;
  final double driverSharePercent;
  final int maxStoresPerOrder;
  final int maxActiveOrdersPerCustomer;

  /// The admin's emergency stop. The server refuses new orders too.
  final bool acceptingOrders;
  final String closedMessage;
  final String supportPhone;

  /// Older versions of the app must update first.
  final int minBuild;

  String get stopMessage => closedMessage.isEmpty ? 'الطلبات متوقفة مؤقتًا، نعود قريبًا' : closedMessage;

  double deliveryFee(int stores) {
    if (stores <= 0) return 0;
    final extra = stores > storesInBaseFee ? stores - storesInBaseFee : 0;
    return roundMoney(baseDeliveryFee + extra * extraStoreFee);
  }
}
