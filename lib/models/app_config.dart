import 'package:latlong2/latlong.dart';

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
    this.serviceLatitude = 26.9056,
    this.serviceLongitude = 31.4359,
    this.serviceRadiusKm = 15,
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
      serviceLatitude: d.numberOrNull('serviceLatitude') ?? def.serviceLatitude,
      serviceLongitude: d.numberOrNull('serviceLongitude') ?? def.serviceLongitude,
      serviceRadiusKm: d.numberOrNull('serviceRadiusKm') ?? def.serviceRadiusKm,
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

  /// Middle of the area served (the town of Tama) and how far from it the
  /// drivers go. Radius 0 = no limit.
  final double serviceLatitude;
  final double serviceLongitude;
  final double serviceRadiusKm;

  /// How far a point is from the middle of the area served, in metres.
  double metresFromCentre(double latitude, double longitude) =>
      const Distance().as(LengthUnit.Meter, _centre, LatLng(latitude, longitude));

  LatLng get _centre => LatLng(serviceLatitude, serviceLongitude);

  /// Same rule as the server, which has the last word.
  bool serves(double latitude, double longitude) =>
      serviceRadiusKm <= 0 || metresFromCentre(latitude, longitude) <= serviceRadiusKm * 1000;

  String get stopMessage => closedMessage.isEmpty ? 'الطلبات متوقفة مؤقتًا، نعود قريبًا' : closedMessage;

  double deliveryFee(int stores) {
    if (stores <= 0) return 0;
    final extra = stores > storesInBaseFee ? stores - storesInBaseFee : 0;
    return roundMoney(baseDeliveryFee + extra * extraStoreFee);
  }
}
