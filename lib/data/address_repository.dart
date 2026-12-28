import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/errors.dart';
import '../models/address.dart';
import '../models/parse.dart';
import 'backend.dart';

class AddressRepository {
  AddressRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Json> _col(String uid) => _db.collection('users/$uid/addresses');

  Stream<List<Address>> watch(String uid) => _col(uid).orderBy('createdAt').watch(Address.fromMap);

  /// Saves the address and returns its id. The first one becomes the default.
  Future<String> save(String uid, Address a, {required bool makeDefault}) => guard(() async {
        final ref = a.id.isEmpty ? _col(uid).doc() : _col(uid).doc(a.id);
        final batch = _db.batch();
        if (makeDefault) await _clearDefault(uid, batch, except: ref.id);
        batch.set(ref, {
          ...a.toMap(),
          'isDefault': makeDefault || a.isDefault,
          if (a.id.isEmpty) 'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        await batch.commit();
        return ref.id;
      });

  Future<void> setDefault(String uid, String id) => guard(() async {
        final batch = _db.batch();
        await _clearDefault(uid, batch, except: id);
        batch.update(_col(uid).doc(id), {'isDefault': true});
        await batch.commit();
      });

  /// Deleting the default address hands the role to another one.
  Future<void> delete(String uid, Address a) => guard(() async {
        final batch = _db.batch()..delete(_col(uid).doc(a.id));
        if (a.isDefault) {
          final others = await _col(uid).limit(2).get();
          final next = others.docs.where((d) => d.id != a.id).firstOrNull;
          if (next != null) batch.update(next.reference, {'isDefault': true});
        }
        await batch.commit();
      });

  Future<void> _clearDefault(String uid, WriteBatch batch, {required String except}) async {
    final current = await _col(uid).where('isDefault', isEqualTo: true).get();
    for (final d in current.docs) {
      if (d.id != except) batch.update(d.reference, {'isDefault': false});
    }
  }
}
