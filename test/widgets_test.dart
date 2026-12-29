import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:talabatak_customer/core/errors.dart';
import 'package:talabatak_customer/models/catalog.dart';
import 'package:talabatak_customer/ui/merchant/hours_field.dart';
import 'package:talabatak_customer/ui/widgets/app_button.dart';
import 'package:talabatak_customer/ui/widgets/charts.dart';
import 'package:talabatak_customer/ui/widgets/data_views.dart';

Widget app(Widget child) => MaterialApp(
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(body: child),
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  testWidgets('a button runs its action once however often it is pressed', (tester) async {
    final done = Completer<void>();
    var runs = 0;
    await tester.pumpWidget(
      app(
        AppButton(
          label: 'حفظ',
          onPressed: () {
            runs++;
            return done.future;
          },
        ),
      ),
    );
    await tester.tap(find.byType(AppButton));
    await tester.pump();
    await tester.tap(find.byType(AppButton), warnIfMissed: false);
    await tester.pump();
    expect(runs, 1);
    done.complete();
    await tester.pumpAndSettle();
    expect(find.text('حفظ'), findsOneWidget);
  });

  testWidgets('a failed action shows its message and the button works again', (tester) async {
    var fail = true;
    await tester.pumpWidget(
      app(
        AppButton(
          label: 'حفظ',
          onPressed: () async {
            if (fail) throw const AppException('المتجر مغلق');
          },
        ),
      ),
    );
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(find.text('المتجر مغلق'), findsOneWidget);
    fail = false;
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('an error inside a bottom sheet appears above it', (tester) async {
    await tester.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => AppButton(
                label: 'حفظ',
                onPressed: () async => throw const AppException('كلمة المرور غير صحيحة'),
              ),
            ),
            child: const Text('افتح'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AlertDialog, 'كلمة المرور غير صحيحة'), findsOneWidget);
    await tester.tap(find.text('حسنًا'));
    await tester.pumpAndSettle();
    expect(find.byType(AppButton), findsOneWidget, reason: 'the sheet stays open');
  });

  testWidgets('live data: loading, then an error with retry, then the data', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      app(
        StreamView<String>(
          stream: () =>
              ++opened == 1 ? Stream.error(const AppException('انقطع الاتصال')) : Stream.value('تم'),
          builder: (_, data) => Text(data),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    expect(find.text('انقطع الاتصال'), findsOneWidget);
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();
    expect(find.text('تم'), findsOneWidget);
    expect(opened, 2);
  });

  testWidgets('working hours always keep at least one day', (tester) async {
    WorkingHours? hours = const WorkingHours(from: 600, to: 1200, days: {5});
    await tester.pumpWidget(
      app(
        StatefulBuilder(
          builder: (_, setState) => HoursField(hours: hours, onChanged: (h) => setState(() => hours = h)),
        ),
      ),
    );
    await tester.tap(find.text('الجمعة'));
    await tester.pump();
    expect(hours!.days, {5});
    await tester.tap(find.text('السبت'));
    await tester.pump();
    expect(hours!.days, {5, 6});
  });

  testWidgets('a chart shows the value of the bar that is touched, oldest on the right', (tester) async {
    await tester.pumpWidget(
      app(
        BarChart(
          title: 'المبيعات',
          bars: const [(label: '1/1', value: 10), (label: '2/1', value: 30)],
          format: (v) => '${v.round()} ج',
        ),
      ),
    );
    expect(find.text('الإجمالي 40 ج'), findsOneWidget);
    final box = tester.getRect(
      find.descendant(of: find.byType(BarChart), matching: find.byType(GestureDetector)).last,
    );
    await tester.tapAt(box.centerRight - const Offset(20, 0));
    await tester.pump();
    expect(find.text('1/1: 10 ج'), findsOneWidget);
    await tester.tapAt(box.centerLeft + const Offset(20, 0));
    await tester.pump();
    expect(find.text('2/1: 30 ج'), findsOneWidget);
  });
}
