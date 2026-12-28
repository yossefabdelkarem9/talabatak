import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

import '../core/errors.dart';
import '../models/parse.dart';

/// Calls the server functions. Everything that touches orders, money or roles
/// goes through here; the app itself has no permission to write them.
class Backend {
  Backend(this._functions);

  final FirebaseFunctions _functions;

  Future<Json> call(String name, [Json data = const {}]) => guard(() async {
        final result = await _functions
            .httpsCallable(name, options: HttpsCallableOptions(timeout: const Duration(seconds: 30)))
            .call<Object?>(data);
        return asJson(result.data);
      });
}

/// A new random document id, generated on the phone.
String newId(FirebaseFirestore db) => db.collection('_').doc().id;

extension DocStream on DocumentReference<Json> {
  Stream<T?> watch<T>(T Function(String id, Json data) parse) => snapshots().map((s) {
        final data = s.data();
        return data == null ? null : parse(s.id, data);
      });
}

extension QueryRead on Query<Json> {
  Stream<List<T>> watch<T>(T Function(String id, Json data) parse) =>
      snapshots().map((s) => [for (final d in s.docs) parse(d.id, d.data())]);
}

/// Loads a long list page by page, so opening a screen never reads more than
/// one page.
class Pager<T> {
  Pager(this._query, this._parse, {this.pageSize = 20});

  final Query<Json> _query;
  final T Function(String id, Json data) _parse;
  final int pageSize;

  DocumentSnapshot<Json>? _last;
  bool hasMore = true;

  Future<List<T>> next() => guard(() async {
        var query = _query.limit(pageSize);
        if (_last != null) query = query.startAfterDocument(_last!);
        final snap = await query.get();
        if (snap.docs.isNotEmpty) _last = snap.docs.last;
        hasMore = snap.docs.length == pageSize;
        return [for (final d in snap.docs) _parse(d.id, d.data())];
      });
}
