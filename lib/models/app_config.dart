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
    );
  }

  final double baseDeliveryFee;
  final int storesInBaseFee;
  final double extraStoreFee;
  final double commissionPercent;
  final double driverSharePercent;
  final int maxStoresPerOrder;
  final int maxActiveOrdersPerCustomer;

  double deliveryFee(int stores) {
    if (stores <= 0) return 0;
    final extra = stores > storesInBaseFee ? stores - storesInBaseFee : 0;
    return roundMoney(baseDeliveryFee + extra * extraStoreFee);
  }
}
