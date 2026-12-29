import 'package:intl/intl.dart';

/// 15 → "15 ج.م", 15.5 → "15.50 ج.م". Western digits, never mirrored in RTL.
String money(num value) {
  final v = roundMoney(value);
  final text = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
  return '\u2066$text\u2069 ج.م';
}

double roundMoney(num value) => (value * 100).round() / 100;

String time(DateTime? t) =>
    t == null ? '—' : DateFormat('h:mm', 'en').format(t) + (t.hour < 12 ? ' ص' : ' م');

/// Minutes since midnight as a clock time.
String clock(int minutes) => time(DateTime(2000, 1, 1, minutes ~/ 60, minutes % 60));

String dateTime(DateTime? t) => t == null ? '—' : '${DateFormat('d/M/yyyy', 'en').format(t)} ${time(t)}';

/// Id of today's totals document: the calendar day in Egypt, as the server
/// writes it. Phones used here are on Egypt time.
String dayKey(DateTime t) => DateFormat('yyyy-MM-dd', 'en').format(t);

/// Keys of [count] days in a row that end [back] days ago, oldest first.
List<String> dayKeys(int count, {int back = 0}) {
  final now = DateTime.now();
  return [for (var i = count - 1; i >= 0; i--) dayKey(DateTime(now.year, now.month, now.day - back - i))];
}

/// "2026-12-29" → "29/12".
String shortDay(String key) => '${int.parse(key.substring(8))}/${int.parse(key.substring(5, 7))}';

/// The oldest day of a report that covers [days] days and ends today.
String firstDayKey(int days) {
  final now = DateTime.now();
  return dayKey(DateTime(now.year, now.month, now.day - days + 1));
}

String distance(double metres) =>
    metres < 1000 ? '${(metres / 10).round() * 10} م' : '${(metres / 1000).toStringAsFixed(1)} كم';

/// Arabic plural for a counted noun: 1 صنف، 2 صنفين، 3 أصناف، 11 صنف.
String counted(int n, {required String one, required String two, required String few}) {
  if (n == 1) return '$one واحد';
  if (n == 2) return two;
  final rest = n % 100;
  return rest >= 3 && rest <= 10 ? '$n $few' : '$n $one';
}

String storesCount(int n) => counted(n, one: 'متجر', two: 'متجرين', few: 'متاجر');
String itemsCount(int n) => counted(n, one: 'صنف', two: 'صنفين', few: 'أصناف');
