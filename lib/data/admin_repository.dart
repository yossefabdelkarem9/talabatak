import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/errors.dart';
import '../core/format.dart';
import '../models/admin.dart';
import '../models/app_user.dart';
import '../models/parse.dart';
import 'backend.dart';

class NewStaff {
  const NewStaff({
    required this.role,
    required this.name,
    required this.phone,
    required this.email,
    required this.password,
    this.storeName = '',
    this.categoryId = '',
    this.address = '',
    this.latitude,
    this.longitude,
  });

  final Role role;
  final String name;
  final String phone;
  final String email;
  final String password;
  final String storeName;
  final String categoryId;
  final String address;
  final double? latitude;
  final double? longitude;
}

class AdminRepository {
  AdminRepository(this._db, this._backend);

  final FirebaseFirestore _db;
  final Backend _backend;

  /// Totals of the last [days] days, today included. One document per day.
  Stream<DayStats> watchStats(int days) => _db
      .collection('stats')
      .where(FieldPath.documentId, isGreaterThanOrEqualTo: firstDayKey(days))
      .watch((_, d) => DayStats.fromMap(d))
      .map((all) => all.fold(const DayStats(), (total, day) => total + day));

  Future<AppUser?> user(String uid) => guard(() async {
    final doc = await _db.doc('users/$uid').get();
    return doc.exists ? AppUser.fromMap(doc.id, doc.data()!) : null;
  });

  /// Empty [password] = unchanged.
  Future<void> updateStaff({
    required String uid,
    required String name,
    required String phone,
    String password = '',
    List<String>? categoryIds,
  }) => _backend.call('adminUpdateStaff', {
    'uid': uid,
    'name': name,
    'phone': phone,
    if (password.isNotEmpty) 'password': password,
    'categoryIds': ?categoryIds,
  });

  Stream<List<DriverInfo>> watchDrivers() =>
      _db.collection('drivers').orderBy('name').limit(200).watch(DriverInfo.fromMap);

  Pager<AppUser> customers() => Pager(
    _db
        .collection('users')
        .where('role', isEqualTo: Role.customer.name)
        .orderBy('createdAt', descending: true),
    AppUser.fromMap,
  );

  Pager<AuditEntry> audit() => Pager(
    _db.collection('audit_logs').orderBy('createdAt', descending: true),
    (_, d) => AuditEntry.fromMap(d),
  );

  Future<void> createStaff(NewStaff s) => _backend.call('adminSaveStaff', {
    'role': s.role.name,
    'name': s.name,
    'phone': s.phone,
    'email': s.email,
    'password': s.password,
    if (s.role == Role.merchant)
      'store': {
        'storeName': s.storeName,
        'categoryId': s.categoryId,
        'address': s.address,
        'latitude': s.latitude,
        'longitude': s.longitude,
      },
  });

  Future<void> setBlocked(String uid, bool blocked) =>
      _backend.call('adminSetBlocked', {'uid': uid, 'blocked': blocked});

  Future<void> saveConfig(Json values) => _backend.call('adminSaveConfig', values);
}
