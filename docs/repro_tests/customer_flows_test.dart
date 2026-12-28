// Each test asserts the CORRECT behaviour: a failure means the bug still exists.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talabatak_customer/core/di/service_locator.dart';
import 'package:talabatak_customer/presentation/providers/address_provider.dart';
import 'package:talabatak_customer/presentation/providers/cart_provider.dart';
import 'package:talabatak_customer/presentation/providers/restaurant_provider.dart';
import 'harness.dart';

void main() {
  testWidgets('control: signed-out user lands on onboarding', (t) async {
    await boot(t, restored: null);
    expect(loc(), '/onboarding');
  });
  testWidgets('B-01 role resolved after a fresh login (merchant)', (t) async {
    await boot(t, r: 'merchant');
    app.router.go('/auth/login');
    await settle(t);
    // the real hub talks to FirebaseFirestore.instance; only check role + route decision
    auth.signInWithEmail(email: 'a@b.com', password: '123456');
    await settle(t);
    debugPrint(
      'LOC ${loc()} role=${auth.userRole} resolverCalls=${role.calls}',
    );
    expect(role.calls, greaterThan(0));
  });
  testWidgets('B-02 verify-email "I verified" button re-checks the user', (
    t,
  ) async {
    await boot(t, restored: user.copyWith(isEmailVerified: false));
    expect(loc(), '/auth/verify-email');
    repo.restored = user; // user clicked the mail link
    await t.tap(find.text('لقد قمت بالتوثيق'));
    await settle(t);
    debugPrint('LOC ${loc()} restoreCalls=${repo.restoreCalls}');
    expect(loc(), '/home');
  });
  testWidgets('B-16 password reset shows success', (t) async {
    await boot(t);
    app.router.go('/auth/forgot-password');
    await settle(t);
    await t.enterText(find.byType(TextFormField), 'a@b.com');
    await t.tap(find.text('إرسال الرابط'));
    await settle(t);
    debugPrint('LOC ${loc()}');
    expect(find.textContaining('تم إرسال الرابط بنجاح'), findsOneWidget);
  });
  testWidgets('B-17 back button on forgot password works', (t) async {
    await boot(t);
    app.router.go('/auth/login');
    await settle(t);
    await t.tap(find.text('نسيت كلمة المرور؟'));
    await settle(t);
    expect(loc(), '/auth/forgot-password');
    await t.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await settle(t);
    expect(t.takeException(), isNull);
    expect(loc(), '/auth/login');
  });
  testWidgets('B-17 back button on phone login works', (t) async {
    await boot(t);
    app.router.go('/auth/login');
    await settle(t);
    await t.tap(find.text('الدخول برقم الهاتف بدلاً من البريد'));
    await settle(t);
    await t.tap(find.byIcon(Icons.arrow_back_ios_rounded));
    await settle(t);
    final e = t.takeException();
    debugPrint('EX $e');
    expect(e, isNull);
    expect(loc(), '/auth/login');
  });
  testWidgets('B-07 store page survives a merchant update elsewhere', (
    t,
  ) async {
    await boot(
      t,
      restored: user,
      seed: () async {
        await merchant('m1', 'مطعم واحد');
        await merchant('m2', 'اتنين');
        await product('m1', 'p1');
      },
    );
    expect(loc(), '/home');
    app.router.push('/restaurants/m1');
    await settle(t);
    expect(find.text('منتج p1'), findsOneWidget);
    debugPrint('R6 menu visible, updating m2');
    await db.collection('merchants').doc('m2').update({'rating': 3.0});
    await settle(t);
    debugPrint(
      'R6 spinner=${find.byType(CircularProgressIndicator).evaluate().length}',
    );
    expect(find.text('منتج p1'), findsOneWidget);
  });
  testWidgets(
    'B-15 checkout sees saved address without opening addresses screen',
    (t) async {
      await boot(
        t,
        restored: user,
        seed: () => db
            .collection('users')
            .doc('u1')
            .collection('addresses')
            .doc('a1')
            .set({
              'userId': 'u1',
              'label': 'المنزل',
              'addressLine1': 'شارع 1',
              'latitude': 30.0,
              'longitude': 31.0,
              'isDefault': true,
            }),
      );
      debugPrint('addr state ${sl<AddressProvider>().state.runtimeType}');
      expect(sl<AddressProvider>().defaultAddress, isNotNull);
    },
  );
  testWidgets('B-20 closed store below minimum cannot be added', (t) async {
    await boot(
      t,
      restored: user,
      seed: () async {
        await merchant('m1', 'مطعم', fee: 30, min: 100, open: false);
        await product('m1', 'p1');
      },
    );
    app.router.push('/restaurants/m1');
    await settle(t);
    await t.tap(find.byIcon(Icons.add_rounded));
    await settle(t);
    final c = sl<CartProvider>().cart;
    debugPrint(
      'closed store, min 100: cart=${c?.subtotal} fee=${c?.deliveryFee}',
    );
    expect(c, isNull, reason: 'store is closed');
  });
  testWidgets('B-19 cart cleared for next user after sign out', (t) async {
    await boot(
      t,
      restored: user,
      seed: () async {
        await merchant('m1', 'مطعم');
        await product('m1', 'p1');
      },
    );
    app.router.push('/restaurants/m1');
    await settle(t);
    await t.tap(find.byIcon(Icons.add_rounded));
    await settle(t);
    await auth.signOut();
    await settle(t);
    expect(sl<CartProvider>().cart, isNull);
  });
  testWidgets('B-43 leaving search is clean', (t) async {
    await boot(t, restored: user);
    app.router.push('/search');
    await settle(t);
    app.router.pop();
    await settle(t);
    expect(t.takeException(), isNull);
  });
  testWidgets('B-38 unapproved store hidden from search', (t) async {
    await boot(
      t,
      restored: user,
      seed: () => merchant('m9', 'محل غير معتمد', approved: false),
    );
    app.router.push('/search');
    await settle(t);
    await t.enterText(find.byType(TextField), 'غير معتمد');
    await settle(t);
    debugPrint('results ${sl<RestaurantProvider>().searchResults.length}');
    expect(sl<RestaurantProvider>().searchResults, isEmpty);
  });
  testWidgets('B-44 search results kept after opening a store and going back', (
    t,
  ) async {
    await boot(t, restored: user, seed: () => merchant('m1', 'مطعم واحد'));
    app.router.push('/search');
    await settle(t);
    await t.enterText(find.byType(TextField), 'واحد');
    await settle(t);
    expect(sl<RestaurantProvider>().searchResults, hasLength(1));
    app.router.push('/restaurants/m1');
    await settle(t);
    app.router.pop();
    await settle(t);
    expect(sl<RestaurantProvider>().searchResults, hasLength(1));
  });
}
