import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:talabatak_customer/models/catalog.dart';

/// Writes demo stores and products the way the server stores them.
Future<void> seedStore(
  FirebaseFirestore db,
  String id, {
  bool open = true,
  double minimum = 0,
  Map<String, Map<String, Object?>> products = const {},
}) async {
  await db.doc('merchants/$id').set({
    'storeName': 'متجر $id',
    'isOpen': open,
    'isApproved': true,
    'minimumOrder': minimum,
    'categoryIds': ['food'],
    'rating': 0,
  });
  for (final MapEntry(:key, :value) in products.entries) {
    await db.doc('merchants/$id/products/$key').set({
      'name': key,
      'price': 10,
      'isAvailable': true,
      'section': '',
      'sortOrder': 0,
      ...value,
    });
  }
}

const sizes = OptionGroup(
  name: 'الحجم',
  required: true,
  choices: [OptionChoice('وسط', 0), OptionChoice('كبير', 35)],
);
const extras = OptionGroup(
  name: 'إضافات',
  max: 2,
  choices: [OptionChoice('جبنة', 20), OptionChoice('زيتون', 10)],
);

Store store(String id, {bool open = true, double minimum = 0}) =>
    Store(id: id, name: 'متجر $id', switchedOn: open, isApproved: true, minimumOrder: minimum);
