// Each test asserts the CORRECT behaviour: a failure means the bug still exists.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'harness.dart';

void main() {
  for (final width in [320.0, 360.0, 390.0, 430.0]) {
    testWidgets('B-42 no overflow at width $width', (t) async {
      final overflows = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        final first = '${d.exception}'.split('\n').first;
        if (first.contains('overflowed')) overflows.add(first);
      };
      await boot(
        t,
        restored: user,
        w: width * 3,
        seed: () => merchant('m1', 'مطعم الشيف الدمياطي'),
      );
      app.router.push('/restaurants/m1');
      await settle(t);
      FlutterError.onError = old;
      expect(overflows.toSet(), isEmpty);
    });
  }
  for (final path in ['/order-success', '/addresses/edit']) {
    testWidgets('B-45 $path opens without extra', (t) async {
      await boot(t, restored: user);
      app.router.go(path);
      await settle(t, 10);
      expect(t.takeException(), isNull);
    });
  }
}
