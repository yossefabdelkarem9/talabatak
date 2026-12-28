import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/di.dart';
import '../core/theme/app_theme.dart';
import '../data/catalog_repository.dart';
import '../data/push.dart';
import '../models/app_user.dart';
import '../state/address_book.dart';
import '../state/cart.dart';
import '../state/driver_tracker.dart';
import '../state/live_config.dart';
import '../state/session.dart';
import 'router.dart';
import 'shared/update_gate.dart';
import 'widgets/offline_banner.dart';

class TalabatakApp extends StatefulWidget {
  const TalabatakApp({super.key});

  @override
  State<TalabatakApp> createState() => _TalabatakAppState();
}

class _TalabatakAppState extends State<TalabatakApp> {
  final Session _session = sl();
  late final GoRouter _router = createRouter(_session);
  StreamSubscription<Object?>? _config;
  String? _boundUid;

  @override
  void initState() {
    super.initState();
    _session.addListener(_bindAccount);
    _bindAccount();
  }

  /// Gives every part of the app the data of the account that is signed in,
  /// and takes it away the moment they sign out.
  void _bindAccount() {
    final uid = _session.isReady ? _session.uid : null;
    if (uid == _boundUid) return;
    _boundUid = uid;
    final customer = _session.role == Role.customer ? uid : null;
    final cart = sl<Cart>()..bind(customer);
    sl<AddressBook>().bind(customer);
    _config?.cancel();
    if (uid != null) {
      _config = sl<CatalogRepository>().watchConfig().listen(
        (c) {
          sl<LiveConfig>().value = c;
          cart.config = c;
        },
        onError: (_) {}, // the server checks every rule itself
      );
    }
    if (uid == null) sl<DriverTracker>().follow(null);
    sl<Push>().bind(
      uid,
      onOpenOrder: (id) {
        if (_session.role == Role.customer) _router.push(Routes.order(id));
      },
    );
  }

  @override
  void dispose() {
    _session.removeListener(_bindAccount);
    _config?.cancel();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _session),
        ChangeNotifierProvider.value(value: sl<LiveConfig>()),
        ChangeNotifierProvider.value(value: sl<Cart>()),
        ChangeNotifierProvider.value(value: sl<AddressBook>()),
        ChangeNotifierProvider.value(value: sl<DriverTracker>()),
      ],
      child: MaterialApp.router(
        title: 'طلباتك',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: _router,
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: UpdateGate(child: OfflineBanner(child: child!)),
        ),
      ),
    );
  }
}
