import 'parse.dart';

class Category {
  const Category({
    required this.id,
    required this.name,
    this.icon = '',
    this.sortOrder = 0,
    this.isActive = true,
  });

  factory Category.fromMap(String id, Json d) => Category(
        id: id,
        name: d.str('name'),
        icon: d.str('icon'),
        sortOrder: d.integer('sortOrder'),
        isActive: d.flag('isActive', or: true),
      );

  final String id;
  final String name;

  /// An emoji.
  final String icon;
  final int sortOrder;
  final bool isActive;
}

class Store {
  const Store({
    required this.id,
    required this.name,
    this.description = '',
    this.logo = '',
    this.cover = '',
    this.phone = '',
    this.address = '',
    this.latitude = 0,
    this.longitude = 0,
    this.categoryIds = const [],
    this.sections = const [],
    this.rating = 0,
    this.reviewsCount = 0,
    this.minimumOrder = 0,
    this.minutes = 30,
    this.isOpen = false,
    this.isApproved = false,
  });

  factory Store.fromMap(String id, Json d) => Store(
        id: id,
        name: d.str('storeName'),
        description: d.str('description'),
        logo: d.str('logo'),
        cover: d.str('coverImage'),
        phone: d.str('phone'),
        address: d.str('address'),
        latitude: d.number('latitude'),
        longitude: d.number('longitude'),
        categoryIds: d.strings('categoryIds'),
        sections: d.strings('sections'),
        rating: d.number('rating'),
        reviewsCount: d.integer('reviewsCount'),
        minimumOrder: d.number('minimumOrder'),
        minutes: d.integer('estimatedDeliveryMinutes'),
        isOpen: d.flag('isOpen'),
        isApproved: d.flag('isApproved'),
      );

  final String id;
  final String name;
  final String description;
  final String logo;
  final String cover;
  final String phone;
  final String address;
  final double latitude;
  final double longitude;
  final List<String> categoryIds;
  final List<String> sections;
  final double rating;
  final int reviewsCount;
  final double minimumOrder;
  final int minutes;
  final bool isOpen;
  final bool isApproved;
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.price,
    this.description = '',
    this.discountPrice,
    this.section = '',
    this.imageUrl = '',
    this.isAvailable = true,
    this.sortOrder = 0,
  });

  factory Product.fromMap(String id, Json d) => Product(
        id: id,
        name: d.str('name'),
        description: d.str('description'),
        price: d.number('price'),
        discountPrice: d.numberOrNull('discountPrice'),
        section: d.str('section'),
        imageUrl: d.str('imageUrl'),
        isAvailable: d.flag('isAvailable', or: true),
        sortOrder: d.integer('sortOrder'),
      );

  final String id;
  final String name;
  final String description;
  final double price;
  final double? discountPrice;
  final String section;
  final String imageUrl;
  final bool isAvailable;
  final int sortOrder;

  bool get hasOffer {
    final d = discountPrice;
    return d != null && d > 0 && d < price;
  }

  /// What the customer pays. Same rule as the server.
  double get unitPrice => hasOffer ? discountPrice! : price;

  int get offerPercent => hasOffer ? ((1 - discountPrice! / price) * 100).round() : 0;
}
