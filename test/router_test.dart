import 'package:flutter_test/flutter_test.dart';
import 'package:talabatak_customer/models/app_user.dart';
import 'package:talabatak_customer/state/session.dart';
import 'package:talabatak_customer/ui/router.dart';

void main() {
  String? go(SessionStatus status, String location, {Role role = Role.customer, bool onboarded = true}) =>
      redirectFor(status: status, role: role, onboardingDone: onboarded, location: location);

  test('each role is kept on its own page', () {
    for (final role in [Role.driver, Role.merchant, Role.admin]) {
      for (final page in ['/', '/cart', '/checkout', '/order/x', '/admin', '/driver', '/merchant']) {
        final home = Routes.homeOf(role);
        expect(
          go(SessionStatus.ready, page, role: role),
          page == home ? isNull : home,
          reason: '$role $page',
        );
      }
    }
  });

  test('a customer opens every customer page and no work page', () {
    for (final page in ['/', '/cart', '/store/1', '/order/1', '/favorites', '/search']) {
      expect(go(SessionStatus.ready, page), isNull);
    }
    for (final page in ['/admin', '/driver', '/merchant', '/login', '/splash']) {
      expect(go(SessionStatus.ready, page), Routes.home);
    }
  });

  test('signed out: onboarding once, then only login pages', () {
    expect(go(SessionStatus.signedOut, '/', onboarded: false), Routes.onboarding);
    expect(go(SessionStatus.signedOut, '/cart'), Routes.login);
    expect(go(SessionStatus.signedOut, '/admin'), Routes.login);
    expect(go(SessionStatus.signedOut, '/login/forgot'), isNull);
  });

  test('blocked and unfinished accounts cannot leave their page', () {
    expect(go(SessionStatus.blocked, '/'), Routes.blocked);
    expect(go(SessionStatus.completeProfile, '/cart'), Routes.completeProfile);
    expect(go(SessionStatus.verifyEmail, '/'), Routes.verifyEmail);
    expect(go(SessionStatus.failed, '/'), Routes.splash);
  });

  test('legal pages are open to everybody', () {
    for (final status in SessionStatus.values) {
      expect(go(status, Routes.privacy), isNull);
      expect(go(status, Routes.terms, role: Role.driver), isNull);
    }
  });
}
