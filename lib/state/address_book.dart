import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/errors.dart';
import '../data/address_repository.dart';
import '../models/address.dart';

/// The customer's saved addresses and the one chosen for delivery.
class AddressBook extends ChangeNotifier {
  AddressBook(this._repo);

  final AddressRepository _repo;
  StreamSubscription<List<Address>>? _sub;
  String? _uid;
  String? _selectedId;

  List<Address> items = const [];
  bool isLoading = true;
  String? error;

  Address? get selected =>
      items.where((a) => a.id == _selectedId).firstOrNull ??
      items.where((a) => a.isDefault).firstOrNull ??
      items.firstOrNull;

  void bind(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _selectedId = null;
    reload();
  }

  void reload() {
    _sub?.cancel();
    items = const [];
    error = null;
    isLoading = _uid != null;
    notifyListeners();
    if (_uid == null) return;
    _sub = _repo
        .watch(_uid!)
        .listen(
          (list) {
            items = list;
            isLoading = false;
            notifyListeners();
          },
          onError: (Object e, StackTrace s) {
            error = toAppException(e, s).message;
            isLoading = false;
            notifyListeners();
          },
        );
  }

  void select(String id) {
    _selectedId = id;
    notifyListeners();
  }

  Future<void> save(Address a) async {
    _selectedId = await _repo.save(_uid!, a, makeDefault: a.isDefault || items.isEmpty);
    notifyListeners();
  }

  Future<void> setDefault(Address a) => _repo.setDefault(_uid!, a.id);
  Future<void> delete(Address a) => _repo.delete(_uid!, a);

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
