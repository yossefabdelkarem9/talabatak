import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/di.dart';
import '../models/address.dart';
import '../models/app_user.dart';
import '../state/session.dart';
import 'admin/admin_home.dart';
import 'auth/blocked_screen.dart';
import 'auth/complete_profile_screen.dart';
import 'auth/forgot_password_screen.dart';
import 'auth/login_screen.dart';
import 'auth/onboarding_screen.dart';
import 'auth/phone_login_screen.dart';
import 'auth/splash_screen.dart';
import 'auth/verify_email_screen.dart';
import 'customer/address_form_screen.dart';
import 'customer/addresses_screen.dart';
import 'customer/cart_screen.dart';
import 'customer/category_screen.dart';
import 'customer/checkout_screen.dart';
import 'customer/customer_home.dart';
import 'customer/favorites_screen.dart';
import 'customer/order_screen.dart';
import 'customer/search_screen.dart';
import 'customer/store_screen.dart';
import 'driver/driver_home.dart';
import 'legal/legal_screen.dart';
import 'merchant/merchant_home.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const login = '/login';
  static const phoneLogin = '/login/phone';
  static const forgotPassword = '/login/forgot';
  static const verifyEmail = '/verify-email';
  static const completeProfile = '/complete-profile';
  static const blocked = '/blocked';

  static const home = '/';
  static const search = '/search';
  static const cart = '/cart';
  static const checkout = '/checkout';
  static const addresses = '/addresses';
  static const addressForm = '/addresses/form';
  static String category(String id) => '/category/$id';
  static String store(String id) => '/store/$id';
  static String order(String id) => '/order/$id';

  static const favorites = '/favorites';

  /// Open to everybody, signed in or not.
  static const privacy = '/legal/privacy';
  static const terms = '/legal/terms';

  static const driver = '/driver';
  static const merchant = '/merchant';
  static const admin = '/admin';

  static String homeOf(Role role) => switch (role) {
    Role.customer => home,
    Role.driver => driver,
    Role.merchant => merchant,
    Role.admin => admin,
  };
}

const onboardingDoneKey = 'onboarding_done';

/// Where someone in this state must be, or null when [location] is fine.
/// One pure function decides access to every screen. (The real protection is
/// the server and the database rules; this only keeps the UI honest.)
String? redirectFor({
  required SessionStatus status,
  required Role role,
  required bool onboardingDone,
  required String location,
}) {
  String? only(String route) => location == route ? null : route;

  if (location == Routes.privacy || location == Routes.terms) return null;

  switch (status) {
    case SessionStatus.loading:
    case SessionStatus.failed:
      return only(Routes.splash);
    case SessionStatus.signedOut:
      if (!onboardingDone) return only(Routes.onboarding);
      return location == Routes.login || location.startsWith('${Routes.login}/') ? null : Routes.login;
    case SessionStatus.verifyEmail:
      return only(Routes.verifyEmail);
    case SessionStatus.completeProfile:
      return only(Routes.completeProfile);
    case SessionStatus.blocked:
      return only(Routes.blocked);
    case SessionStatus.ready:
      if (role != Role.customer) return only(Routes.homeOf(role));
      const notForCustomers = [
        Routes.splash, Routes.onboarding, Routes.login, Routes.verifyEmail, Routes.completeProfile, //
        Routes.blocked, Routes.driver, Routes.merchant, Routes.admin,
      ];
      final outside = notForCustomers.any((r) => location == r || location.startsWith('$r/'));
      return outside ? Routes.home : null;
  }
}

GoRouter createRouter(Session session) {
  GoRoute page(String path, Widget Function(GoRouterState s) build) =>
      GoRoute(path: path, builder: (_, state) => build(state));

  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: session,
    redirect: (_, state) => redirectFor(
      status: session.status,
      role: session.role,
      onboardingDone: sl<SharedPreferences>().getBool(onboardingDoneKey) ?? false,
      location: state.matchedLocation,
    ),
    // An unknown link simply opens the person's own home page.
    onException: (_, _, router) => router.go(Routes.homeOf(session.role)),
    routes: [
      page(Routes.splash, (_) => const SplashScreen()),
      page(Routes.onboarding, (_) => const OnboardingScreen()),
      page(Routes.login, (_) => const LoginScreen()),
      page(Routes.phoneLogin, (_) => const PhoneLoginScreen()),
      page(Routes.forgotPassword, (_) => const ForgotPasswordScreen()),
      page(Routes.verifyEmail, (_) => const VerifyEmailScreen()),
      page(Routes.completeProfile, (_) => const CompleteProfileScreen()),
      page(Routes.blocked, (_) => const BlockedScreen()),
      page(Routes.home, (_) => const CustomerHome()),
      page(Routes.search, (_) => const SearchScreen()),
      page('/category/:id', (s) => CategoryScreen(categoryId: s.pathParameters['id']!)),
      page('/store/:id', (s) => StoreScreen(storeId: s.pathParameters['id']!)),
      page(Routes.cart, (_) => const CartScreen()),
      page(Routes.checkout, (_) => const CheckoutScreen()),
      page('/order/:id', (s) => OrderScreen(orderId: s.pathParameters['id']!)),
      page(Routes.addresses, (_) => const AddressesScreen()),
      page(
        Routes.addressForm,
        (s) => AddressFormScreen(address: s.extra is Address ? s.extra! as Address : null),
      ),
      page(Routes.favorites, (_) => const FavoritesScreen()),
      page(Routes.privacy, (_) => const LegalScreen.privacy()),
      page(Routes.terms, (_) => const LegalScreen.terms()),
      page(Routes.driver, (_) => const DriverHome()),
      page(Routes.merchant, (_) => const MerchantHome()),
      page(Routes.admin, (_) => const AdminHome()),
    ],
  );
}
