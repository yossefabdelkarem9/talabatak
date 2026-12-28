import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:talabatak_customer/models/app_config.dart';
import 'package:talabatak_customer/models/catalog.dart';
import 'package:talabatak_customer/models/order.dart';
import 'package:talabatak_customer/models/search_index.dart';

import 'fixtures.dart';

void main() {
  test('delivery fee: 15 for one or two stores, +10 for each extra', () {
    const c = AppConfig();
    expect([1, 2, 3, 4, 5].map(c.deliveryFee), [15, 15, 25, 35, 45]);
  });

  test('config keeps its defaults when a field is missing or broken', () {
    final c = AppConfig.fromMap({'baseDeliveryFee': 'x', 'extraStoreFee': 12});
    expect(c.baseDeliveryFee, 15);
    expect(c.extraStoreFee, 12);
    expect(c.acceptingOrders, isTrue);
  });

  test('options price follows the same rules as the server', () {
    const p = Product(id: 'p', name: 'بيتزا', price: 110, options: [sizes, extras]);
    Selection s(String g, String c) => (group: g, choice: c);
    expect(p.needsChoice, isTrue);
    expect(p.optionsPrice([s('الحجم', 'كبير'), s('إضافات', 'جبنة')]), 55);
    expect(p.optionsPrice([s('الحجم', 'وسط')]), 0);
    for (final bad in [
      <Selection>[],
      [s('الحجم', 'وسط'), s('الحجم', 'كبير')],
      [s('الحجم', 'صغير')],
      [s('الحجم', 'وسط'), s('إضافات', 'جبنة'), s('إضافات', 'جبنة')],
      [s('الحجم', 'وسط'), s('غريب', 'شيء')],
    ]) {
      expect(p.optionsPrice(bad), isNull, reason: '$bad');
    }
  });

  test('working hours, including after midnight', () {
    const night = WorkingHours(from: 18 * 60, to: 2 * 60, days: {6}); // Saturday
    // 2026-01-03 is a Saturday.
    expect(night.contains(DateTime(2026, 1, 3, 23)), isTrue);
    expect(night.contains(DateTime(2026, 1, 4, 1)), isTrue);
    expect(night.contains(DateTime(2026, 1, 4, 2)), isFalse);
    expect(night.contains(DateTime(2026, 1, 3, 1)), isFalse);
    expect(WorkingHours.parse(night.toJson())!.contains(DateTime(2026, 1, 3, 23)), isTrue);
    expect(WorkingHours.parse({}), isNull);
  });

  test('a damaged order document still opens', () {
    final o = Order.fromMap('x', {'status': 'nonsense', 'stores': 5, 'total': null});
    expect(o.stores, isEmpty);
    expect(o.canRate, isFalse);
    expect(o.canCancel, isFalse);
  });

  test('a late order says who is late', () {
    final start = DateTime(2026, 1, 1, 12);
    final createdAt = Timestamp.fromDate(start);
    Order order(Map<String, Object?> d) => Order.fromMap('x', {
      'active': true,
      'createdAt': createdAt,
      'merchantIds': ['a'],
      ...d,
    });
    final waiting = order({
      'status': 'received',
      'stores': {
        'a': {'name': 'الأول', 'status': 'received', 'items': <Object?>[]},
      },
    });
    expect(waiting.delayAt(start.add(const Duration(minutes: 4))), isNull);
    expect(waiting.delayAt(start.add(const Duration(minutes: 6))), contains('الأول'));
  });

  test('search ignores Arabic spelling differences', () {
    expect(normalizeArabic('أُكلة'), normalizeArabic('اكله'));
    expect(normalizeArabic('مكرونه'), normalizeArabic('مكرونة'));
  });
}
