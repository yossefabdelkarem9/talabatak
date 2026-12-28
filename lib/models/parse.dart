import 'package:cloud_firestore/cloud_firestore.dart';

typedef Json = Map<String, dynamic>;

/// Tolerant readers: a missing or wrong field gives a safe default instead of
/// crashing the screen.
extension ReadJson on Json {
  String str(String key) => this[key] is String ? this[key] as String : '';
  String? strOrNull(String key) {
    final v = str(key);
    return v.isEmpty ? null : v;
  }

  double number(String key) => this[key] is num ? (this[key] as num).toDouble() : 0;
  double? numberOrNull(String key) => this[key] is num ? (this[key] as num).toDouble() : null;
  int integer(String key) => number(key).round();
  bool flag(String key, {bool or = false}) => this[key] is bool ? this[key] as bool : or;
  DateTime? date(String key) => asDate(this[key]);
  Json child(String key) => asJson(this[key]);
  List<String> strings(String key) =>
      this[key] is List ? (this[key] as List).whereType<String>().toList() : const [];
  List<Json> maps(String key) =>
      this[key] is List ? (this[key] as List).whereType<Map>().map(asJson).toList() : const [];
}

Json asJson(Object? value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

DateTime? asDate(Object? value) => value is Timestamp ? value.toDate() : null;
