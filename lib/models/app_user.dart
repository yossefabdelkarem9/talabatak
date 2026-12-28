import 'parse.dart';

/// What a signed-in person can do. Decided only by the server.
enum Role {
  customer('عميل'),
  driver('سائق'),
  merchant('متجر'),
  admin('إدارة');

  const Role(this.label);
  final String label;

  static Role parse(Object? value) =>
      Role.values.firstWhere((r) => r.name == value, orElse: () => Role.customer);
}

class AppUser {
  const AppUser({
    required this.uid,
    this.name = '',
    this.phone = '',
    this.email = '',
    this.photoUrl = '',
    this.role = Role.customer,
    this.isBlocked = false,
    this.createdAt,
    this.favorites = const [],
  });

  factory AppUser.fromMap(String uid, Json d) => AppUser(
    uid: uid,
    name: d.str('name'),
    phone: d.str('phone'),
    email: d.str('email'),
    photoUrl: d.str('photoUrl'),
    role: Role.parse(d['role']),
    isBlocked: d.flag('isBlocked') || !d.flag('isActive', or: true),
    createdAt: d.date('createdAt'),
    favorites: d.strings('favorites'),
  );

  final String uid;
  final String name;
  final String phone;
  final String email;
  final String photoUrl;
  final Role role;
  final bool isBlocked;
  final DateTime? createdAt;

  /// Ids of favourite stores.
  final List<String> favorites;

  /// Orders need a name and a phone the driver can call.
  bool get isComplete => name.trim().length >= 2 && phone.isNotEmpty;
}
