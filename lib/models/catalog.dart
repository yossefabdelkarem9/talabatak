import '../core/format.dart';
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

/// Daily working hours in minutes since midnight. A shift may pass midnight;
/// its late hours belong to the day it started.
class WorkingHours {
  const WorkingHours({required this.from, required this.to, required this.days});

  static WorkingHours? parse(Json d) => d.isEmpty
      ? null
      : WorkingHours(
          from: d.integer('from'),
          to: d.integer('to'),
          days: d['days'] is List
              ? (d['days'] as List).whereType<num>().map((n) => n.toInt()).toSet()
              : const {},
        );

  static const allDays = {0, 1, 2, 3, 4, 5, 6};

  final int from;
  final int to;

  /// 0 = Sunday, like the server.
  final Set<int> days;

  /// Same rule as `isStoreOpen` on the server, which has the last word.
  bool contains(DateTime t) {
    final minutes = t.hour * 60 + t.minute;
    final today = days.contains(t.weekday % 7);
    if (from == to) return today;
    if (from < to) return today && minutes >= from && minutes < to;
    return (today && minutes >= from) || (days.contains((t.weekday + 6) % 7) && minutes < to);
  }

  Json toJson() => {'from': from, 'to': to, 'days': days.toList()..sort()};
}

/// A question the store asks about a product: a size, or extras.
class OptionGroup {
  const OptionGroup({required this.name, required this.choices, this.required = false, this.max = 1});

  factory OptionGroup.fromMap(Json d) => OptionGroup(
    name: d.str('name'),
    required: d.flag('required'),
    max: d.integer('max').clamp(1, 20),
    choices: d.maps('choices').map((c) => OptionChoice(c.str('name'), c.number('price'))).toList(),
  );

  final String name;
  final List<OptionChoice> choices;

  /// The customer must choose before ordering.
  final bool required;

  /// How many choices may be taken together.
  final int max;

  Json toJson() => {
    'name': name,
    'required': required,
    'max': max,
    'choices': [
      for (final c in choices) {'name': c.name, 'price': c.price},
    ],
  };
}

class OptionChoice {
  const OptionChoice(this.name, this.price);

  final String name;

  /// Added to the product's price.
  final double price;
}

/// One answer: "size: large".
typedef Selection = ({String group, String choice});

List<Selection> parseSelection(List<Json> raw) => [
  for (final o in raw) (group: o.str('group'), choice: o.str('choice')),
];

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
    this.switchedOn = false,
    this.hours,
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
    switchedOn: d.flag('isOpen'),
    hours: WorkingHours.parse(d.child('hours')),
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

  /// The owner's own open/closed switch.
  final bool switchedOn;

  /// Null = no fixed hours, only the switch.
  final WorkingHours? hours;
  final bool isApproved;

  /// Taking orders at this moment.
  bool get isOpen => switchedOn && (hours?.contains(DateTime.now()) ?? true);
}

class Review {
  const Review({
    required this.stars,
    required this.comment,
    required this.customerName,
    this.code = '',
    this.createdAt,
  });

  factory Review.fromMap(Json d) => Review(
    stars: d.integer('stars').clamp(1, 5),
    comment: d.str('comment'),
    customerName: d.str('customerName'),
    code: d.str('code'),
    createdAt: d.date('createdAt'),
  );

  final int stars;
  final String comment;
  final String customerName;
  final String code;
  final DateTime? createdAt;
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
    this.options = const [],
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
    options: d.maps('options').map(OptionGroup.fromMap).toList(),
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
  final List<OptionGroup> options;

  /// Cannot go into the cart without asking the customer something.
  bool get needsChoice => options.any((g) => g.required);

  bool get hasOffer {
    final d = discountPrice;
    return d != null && d > 0 && d < price;
  }

  /// What the customer pays. Same rule as the server.
  double get unitPrice => hasOffer ? discountPrice! : price;

  int get offerPercent => hasOffer ? ((1 - discountPrice! / price) * 100).round() : 0;

  /// Extra price of [selection], or null when it no longer fits the product
  /// (removed choice, missing size, too many extras). Same rule as the server.
  double? optionsPrice(List<Selection> selection) {
    var price = 0.0;
    var used = 0;
    for (final group in options) {
      final picked = {
        for (final s in selection)
          if (s.group == group.name) s.choice,
      };
      if (picked.length > group.max || (group.required && picked.isEmpty)) return null;
      for (final choice in group.choices.where((c) => picked.contains(c.name))) {
        price += choice.price;
        used++;
      }
    }
    return used == selection.length ? roundMoney(price) : null;
  }
}
