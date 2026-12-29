import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/format.dart';
import '../models/account.dart';
import 'backend.dart';

/// Balances of drivers and stores. Read-only here: money moves only inside
/// server functions.
class AccountRepository {
  AccountRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final Backend _backend;

  Stream<Account?> watch(String id) => _db.doc('accounts/$id').watch(Account.fromMap);

  /// The last [days] days by day key, today included. Quiet days are missing.
  Stream<Map<String, DayTotals>> watchDays(String id, int days) => _db
      .collection('accounts/$id/days')
      .where(FieldPath.documentId, isGreaterThanOrEqualTo: firstDayKey(days))
      .watch((day, d) => MapEntry(day, DayTotals.fromMap(d)))
      .map(Map.fromEntries);

  Pager<AccountEntry> entries(String id) => Pager(
    _db.collection('accounts/$id/entries').orderBy('createdAt', descending: true),
    AccountEntry.fromMap,
  );

  /// Admin: drivers holding the most cash first, or stores owed the most.
  Stream<List<Account>> watchAll(String type) => _db
      .collection('accounts')
      .where('type', isEqualTo: type)
      .orderBy('balance')
      .limit(200)
      .watch(Account.fromMap);

  /// Admin: every payment recorded, newest first.
  Pager<Payment> payments() =>
      Pager(_db.collection('payments').orderBy('createdAt', descending: true), (_, d) => Payment.fromMap(d));

  String newPaymentId() => newId(_db);

  /// [incoming]: the account handed cash to the platform. Otherwise the
  /// platform paid the account. [paymentId] makes a retry harmless.
  Future<void> recordPayment({
    required String accountId,
    required String paymentId,
    required double amount,
    required bool incoming,
    String note = '',
  }) => _backend.call('adminRecordPayment', {
    'accountId': accountId,
    'paymentId': paymentId,
    'amount': amount,
    'direction': incoming ? 'in' : 'out',
    'note': note,
  });
}
