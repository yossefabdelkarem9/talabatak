import 'parse.dart';

/// Running balance of a driver or a store, written only by the server.
///
/// `balance > 0`: the platform owes the account.
/// `balance < 0`: the account owes the platform (a driver holding cash).
class Account {
  const Account({
    required this.id,
    required this.type,
    required this.name,
    this.earned = 0,
    this.collected = 0,
    this.paidOut = 0,
    this.paidIn = 0,
    this.balance = 0,
    this.orders = 0,
  });

  factory Account.fromMap(String id, Json d) => Account(
    id: id,
    type: d.str('type'),
    name: d.str('name'),
    earned: d.number('earned'),
    collected: d.number('collected'),
    paidOut: d.number('paidOut'),
    paidIn: d.number('paidIn'),
    balance: d.number('balance'),
    orders: d.integer('orders'),
  );

  final String id;
  final String type;
  final String name;

  /// Everything earned so far.
  final double earned;

  /// Cash taken from customers (drivers only).
  final double collected;

  /// Paid by the platform to the account.
  final double paidOut;

  /// Handed by the account to the platform.
  final double paidIn;
  final double balance;
  final int orders;

  bool get isDriver => type == 'driver';
}

class AccountEntry {
  const AccountEntry({
    required this.id,
    required this.kind,
    this.code = '',
    this.earned = 0,
    this.sales = 0,
    this.collected = 0,
    this.amount = 0,
    this.balanceChange = 0,
    this.note = '',
    this.createdAt,
  });

  factory AccountEntry.fromMap(String id, Json d) => AccountEntry(
    id: id,
    kind: d.str('kind'),
    code: d.str('code'),
    earned: d.number('earned'),
    sales: d.number('sales'),
    collected: d.number('collected'),
    amount: d.number('amount'),
    balanceChange: d.number('balanceChange'),
    note: d.str('note'),
    createdAt: d.date('createdAt'),
  );

  final String id;

  /// order, paidIn or paidOut.
  final String kind;
  final String code;
  final double earned;
  final double sales;
  final double collected;
  final double amount;
  final double balanceChange;
  final String note;
  final DateTime? createdAt;
}

/// Name with what it added up to: a product, a store or a driver in a report.
class Tally {
  const Tally(this.name, this.count, this.amount);

  final String name;
  final int count;
  final double amount;

  Tally operator +(Tally o) => Tally(name, count + o.count, amount + o.amount);
}

/// Reads `{id: {name, orders|quantity, amount}}`.
Map<String, Tally> parseTallies(Json d, String count) => {
  for (final id in d.keys)
    id: Tally(d.child(id).str('name'), d.child(id).integer(count), d.child(id).number('amount')),
};

Map<String, Tally> addTallies(Map<String, Tally> a, Map<String, Tally> b) => {
  ...a,
  for (final MapEntry(:key, :value) in b.entries) key: a.containsKey(key) ? a[key]! + value : value,
};

/// Largest amount first.
List<Tally> ranked(Map<String, Tally> all) =>
    all.values.toList()..sort((a, b) => b.amount.compareTo(a.amount));

/// Counts for each hour of the day, 0 to 23.
List<int> parseHours(Json d) => [for (var h = 0; h < 24; h++) d.integer('$h')];

List<int> addHours(List<int> a, List<int> b) => a.isEmpty
    ? b
    : b.isEmpty
    ? a
    : [for (var h = 0; h < 24; h++) a[h] + b[h]];

/// What a driver or a store did in one day, or in several added together.
class DayTotals {
  const DayTotals({
    this.orders = 0,
    this.earned = 0,
    this.sales = 0,
    this.collected = 0,
    this.hours = const [],
    this.products = const {},
  });

  factory DayTotals.fromMap(Json d) => DayTotals(
    orders: d.integer('orders'),
    earned: d.number('earned'),
    sales: d.number('sales'),
    collected: d.number('collected'),
    hours: parseHours(d.child('hours')),
    products: parseTallies(d.child('products'), 'quantity'),
  );

  DayTotals operator +(DayTotals o) => DayTotals(
    orders: orders + o.orders,
    earned: earned + o.earned,
    sales: sales + o.sales,
    collected: collected + o.collected,
    hours: addHours(hours, o.hours),
    products: addTallies(products, o.products),
  );

  final int orders;
  final double earned;
  final double sales;
  final double collected;
  final List<int> hours;
  final Map<String, Tally> products;
}

/// Money that changed hands between the platform and an account.
class Payment {
  const Payment({
    required this.name,
    required this.isDriver,
    required this.incoming,
    required this.amount,
    this.note = '',
    this.byName = '',
    this.createdAt,
  });

  factory Payment.fromMap(Json d) => Payment(
    name: d.str('name'),
    isDriver: d.str('type') == 'driver',
    incoming: d.flag('incoming'),
    amount: d.number('amount'),
    note: d.str('note'),
    byName: d.str('byName'),
    createdAt: d.date('createdAt'),
  );

  final String name;
  final bool isDriver;
  final bool incoming;
  final double amount;
  final String note;

  /// The admin who recorded it.
  final String byName;
  final DateTime? createdAt;
}
