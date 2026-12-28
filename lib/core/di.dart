import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/account_repository.dart';
import '../data/address_repository.dart';
import '../data/admin_repository.dart';
import '../data/auth_repository.dart';
import '../data/backend.dart';
import '../data/catalog_repository.dart';
import '../data/image_repository.dart';
import '../data/live_location.dart';
import '../data/order_repository.dart';
import '../data/push.dart';
import '../state/address_book.dart';
import '../state/cart.dart';
import '../state/driver_tracker.dart';
import '../state/live_config.dart';
import '../state/session.dart';
import 'env.dart';

final sl = GetIt.instance;

void registerServices({
  required SharedPreferences prefs,
  required FirebaseAuth auth,
  required FirebaseFirestore db,
  required FirebaseFunctions functions,
  required FirebaseDatabase realtime,
  required FirebaseStorage storage,
}) {
  final backend = Backend(functions);
  sl
    ..registerSingleton(prefs)
    ..registerSingleton(backend)
    ..registerSingleton(AuthRepository(auth, db, backend))
    ..registerSingleton(CatalogRepository(db))
    ..registerSingleton(AddressRepository(db))
    ..registerSingleton(OrderRepository(db, backend))
    ..registerSingleton(AccountRepository(db, backend))
    ..registerSingleton(AdminRepository(db, backend))
    ..registerSingleton(ImageRepository(storage, db))
    ..registerSingleton(LiveLocation(realtime))
    ..registerSingleton(Push(db))
    ..registerSingleton(Session(sl(), requireVerifiedEmail: !AppEnv.isLocal))
    ..registerSingleton(LiveConfig())
    ..registerSingleton(Cart(prefs, sl()))
    ..registerSingleton(AddressBook(sl()))
    ..registerSingleton(DriverTracker(sl()));
}
