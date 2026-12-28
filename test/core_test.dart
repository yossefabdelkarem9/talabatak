import 'dart:async';
import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:talabatak_customer/core/env.dart';
import 'package:talabatak_customer/core/errors.dart';
import 'package:talabatak_customer/core/format.dart';
import 'package:talabatak_customer/core/validators.dart';

void main() {
  setUpAll(() => initializeDateFormatting('en'));

  test('phone numbers: Arabic digits, +20 and spaces become one form', () {
    for (final typed in ['01012345678', '٠١٠١٢٣٤٥٦٧٨', '+20 101 234 5678', '0020-1012345678', '1012345678']) {
      expect(normalizePhone(typed), '+201012345678', reason: typed);
    }
    for (final wrong in ['', '0101234567', '01312345678', '0221234567', 'abc', '010123456789']) {
      expect(normalizePhone(wrong), isNull, reason: wrong);
    }
    expect(localPhone('+201012345678'), '01012345678');
  });

  test('numbers typed on an Arabic keyboard', () {
    expect(parseNumber('١٢٫٥'), 12.5);
    expect(parseNumber(' 7 '), 7);
    expect(parseNumber('x'), isNull);
    expect(Validators.amount('السعر', min: 1, max: 5)('9'), isNotNull);
    expect(Validators.amount('السعر', min: 1, max: 5)('٣'), isNull);
    // "NaN" and "Infinity" parse as numbers but are not amounts.
    expect(Validators.amount('السعر')('NaN'), isNotNull);
    expect(Validators.amount('السعر')('Infinity'), isNotNull);
  });

  test('money, times and Arabic plurals', () {
    expect(money(15), contains('15'));
    expect(money(15), isNot(contains('.0')));
    expect(money(15.5), contains('15.50'));
    expect(clock(0), '12:00 ص');
    expect(clock(13 * 60 + 5), '1:05 م');
    expect([1, 2, 3, 11].map(storesCount), ['متجر واحد', 'متجرين', '3 متاجر', '11 متجر']);
    expect(distance(990), '990 م');
    expect(distance(2500), '2.5 كم');
  });

  test('errors: the person always gets a clear Arabic sentence', () {
    AppException of(Object e) => toAppException(e, StackTrace.empty);
    // Our server's own message passes through unchanged.
    expect(
      of(FirebaseFunctionsException(code: 'failed-precondition', message: 'المتجر مغلق')).message,
      'المتجر مغلق',
    );
    // Technical failures never leak their English text.
    for (final e in [
      FirebaseFunctionsException(code: 'internal', message: 'INTERNAL'),
      FirebaseException(plugin: 'x', code: 'strange', message: 'boom'),
      StateError('bad'),
      TimeoutException('t'),
    ]) {
      expect(of(e).message, matches(RegExp('^[\u0600-\u06FF]')), reason: '$e');
    }
    expect(of(const AppException('كما هي')).message, 'كما هي');
  });

  test('build number in the code matches pubspec.yaml', () {
    final version = RegExp(
      r'^version: .*\+(\d+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(AppEnv.buildNumber, int.parse(version![1]!));
  });

  test('without build flags the app is local and cannot reach the real project', () {
    expect(AppEnv.isLocal, isTrue);
    expect(AppEnv.localProjectId, startsWith('demo-'));
  });
}
