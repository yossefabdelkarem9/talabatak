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

class DayTotals {
  const DayTotals({this.orders = 0, this.earned = 0, this.collected = 0});

  factory DayTotals.fromMap(Json d) =>
      DayTotals(orders: d.integer('orders'), earned: d.number('earned'), collected: d.number('collected'));

  DayTotals operator +(DayTotals o) =>
      DayTotals(orders: orders + o.orders, earned: earned + o.earned, collected: collected + o.collected);

  final int orders;
  final double earned;
  final double collected;
}
