// Boots the real router and screens with a fake auth repository and Firestore.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:talabatak_customer/core/di/service_locator.dart';
import 'package:talabatak_customer/core/errors/failures.dart';
import 'package:talabatak_customer/core/router/app_router.dart';
import 'package:talabatak_customer/core/services/role_resolver.dart';
import 'package:talabatak_customer/data/repositories/firestore_order_repository.dart';
import 'package:talabatak_customer/data/services/firestore_service.dart';
import 'package:talabatak_customer/domain/entities/user_entity.dart';
import 'package:talabatak_customer/domain/repositories/auth_repository.dart';
import 'package:talabatak_customer/domain/repositories/order_repository.dart';
import 'package:talabatak_customer/domain/repositories/storage_repository.dart';
import 'package:talabatak_customer/presentation/providers/address_provider.dart';
import 'package:talabatak_customer/presentation/providers/auth_provider.dart';
import 'package:talabatak_customer/presentation/providers/cart_provider.dart';
import 'package:talabatak_customer/presentation/providers/category_provider.dart';
import 'package:talabatak_customer/presentation/providers/menu_provider.dart';
import 'package:talabatak_customer/presentation/providers/order_provider.dart';
import 'package:talabatak_customer/presentation/providers/profile_provider.dart';
import 'package:talabatak_customer/presentation/providers/restaurant_provider.dart';

const user = UserEntity(
  uid: 'u1',
  name: 'أحمد علي',
  email: 'a@b.com',
  phone: null,
  photoUrl: null,
  role: 'customer',
  isActive: true,
  isBlocked: false,
  isEmailVerified: true,
);

class FakeAuthRepo implements AuthRepository {
  final ctrl = StreamController<UserEntity?>.broadcast();
  UserEntity? restored;
  UserEntity? current;
  UserEntity signInAs = user;
  AuthFailure? signInFailure;
  int restoreCalls = 0;
  @override
  Stream<UserEntity?> get authStateChanges => ctrl.stream;
  @override
  UserEntity? get currentUser => current;
  @override
  Future<UserEntity?> restoreSession() async {
    restoreCalls++;
    return current = restored;
  }

  Future<Either<AuthFailure, UserEntity>> _in() async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (signInFailure != null) return Left(signInFailure!);
    return Right(current = signInAs);
  }

  @override
  Future<Either<AuthFailure, UserEntity>> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) => _in();
  @override
  Future<Either<AuthFailure, UserEntity>> registerWithEmailAndPassword({
    required String email,
    required String password,
  }) => _in();
  @override
  Future<Either<AuthFailure, void>> sendPasswordResetEmail(String email) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return const Right(null);
  }

  @override
  Future<Either<AuthFailure, void>> sendEmailVerification() async =>
      const Right(null);
  @override
  Future<Either<AuthFailure, void>> signOut() async {
    current = null;
    return const Right(null);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeStorage implements StorageRepository {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeRole implements RoleResolver {
  FakeRole(this.role);
  String role;
  int calls = 0;
  @override
  Future<String> resolve() async {
    calls++;
    return role;
  }
}

late FakeAuthRepo repo;
late FakeRole role;
late FakeFirebaseFirestore db;
late AppRouter app;

bool _f = false;
Future<void> fonts() async {
  if (_f) return;
  _f = true;
  for (final fam in ['Cairo', 'Roboto']) {
    final l = FontLoader(fam);
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      l.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
    }
    await l.load();
  }
  final m = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await m.load();
}

Future<void> boot(
  WidgetTester t, {
  UserEntity? restored,
  String r = 'customer',
  Future<void> Function()? seed,
  OrderRepository? orders,
  double w = 1170,
}) async {
  await t.runAsync(fonts);
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = Size(w, 2532);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await sl.reset();
  sl.allowReassignment = true;
  await setupServiceLocator();
  repo = FakeAuthRepo()..restored = restored;
  role = FakeRole(r);
  db = FakeFirebaseFirestore();
  if (seed != null) await seed();
  sl.registerLazySingleton<AuthRepository>(() => repo);
  sl.registerLazySingleton<RoleResolver>(() => role);
  sl.registerLazySingleton<FirestoreService>(
    () => FirestoreService(firestore: db),
  );
  sl.registerLazySingleton<OrderRepository>(
    () => orders ?? FirestoreOrderRepository(firestore: db),
  );
  sl.registerLazySingleton<StorageRepository>(() => FakeStorage());
  final auth = sl<AuthProvider>();
  app = AppRouter(authProvider: auth);
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: sl<AddressProvider>()),
        ChangeNotifierProvider.value(value: sl<CategoryProvider>()),
        ChangeNotifierProvider.value(value: sl<RestaurantProvider>()),
        ChangeNotifierProvider.value(value: sl<MenuProvider>()),
        ChangeNotifierProvider.value(value: sl<ProfileProvider>()),
        ChangeNotifierProvider.value(value: sl<CartProvider>()..loadCart()),
        ChangeNotifierProvider.value(value: sl<OrderProvider>()),
      ],
      child: MaterialApp.router(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: app.router,
      ),
    ),
  );
  await settle(t);
}

Future<void> settle(WidgetTester t, [int n = 30]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

String loc() =>
    app.router.routerDelegate.currentConfiguration.last.matchedLocation;
AuthProvider get auth => sl<AuthProvider>();
Future<void> merchant(
  String id,
  String name, {
  bool open = true,
  double fee = 30,
  double min = 0,
  bool approved = true,
}) => db.collection('merchants').doc(id).set({
  'storeName': name,
  'isApproved': approved,
  'isOpen': open,
  'deliveryFee': fee,
  'minimumOrder': min,
  'rating': 4.5,
  'storeType': 'food',
  'latitude': 30.1,
  'longitude': 31.2,
  'address': 'x',
});
Future<void> product(String m, String p) =>
    db.collection('merchants').doc(m).collection('products').doc(p).set({
      'name': 'منتج $p',
      'price': 20.0,
      'category': 'cat1',
      'isAvailable': true,
      'sortOrder': 0,
    });
