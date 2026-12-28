import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';

import 'logger.dart';

/// The only error the UI ever sees. [message] is Arabic and safe to show.
class AppException implements Exception {
  const AppException(this.message, {this.code = 'unknown', this.details});

  final String message;
  final String code;
  final Object? details;

  @override
  String toString() => 'AppException($code): $message';
}

/// Runs [action] and turns any failure into an [AppException].
Future<T> guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } catch (error, stack) {
    throw toAppException(error, stack);
  }
}

AppException toAppException(Object error, [StackTrace? stack]) {
  if (error is AppException) return error;
  // Our own server functions already answer in Arabic.
  if (error is FirebaseFunctionsException && !_technical.contains(error.code)) {
    return AppException(error.message ?? _general, code: error.code, details: error.details);
  }
  if (error is FirebaseException) {
    final message = _messages[error.code];
    if (message == null) Log.error('Unexpected ${error.plugin}/${error.code}', error, stack);
    return AppException(message ?? _general, code: error.code);
  }
  if (error is TimeoutException) {
    return const AppException(_offline, code: 'timeout');
  }
  Log.error('Unexpected error', error, stack);
  return const AppException(_general);
}

const _general = 'حدث خطأ غير متوقع. حاول مرة أخرى.';
const _offline = 'تعذّر الاتصال. تأكد من الإنترنت وحاول مرة أخرى.';
const _technical = {'internal', 'unavailable', 'deadline-exceeded', 'unknown', 'not-found-function'};

const _messages = {
  'unavailable': _offline,
  'deadline-exceeded': _offline,
  'network-request-failed': _offline,
  'permission-denied': 'ليس لديك صلاحية لهذا الإجراء.',
  'unauthorized': 'ليس لديك صلاحية لرفع هذا الملف.',
  'unauthenticated': 'سجّل الدخول أولًا.',
  'not-found': 'العنصر غير موجود.',
  // Sign-in
  'invalid-credential': 'البريد أو كلمة المرور غير صحيحة.',
  'wrong-password': 'البريد أو كلمة المرور غير صحيحة.',
  'user-not-found': 'البريد أو كلمة المرور غير صحيحة.',
  'invalid-email': 'البريد الإلكتروني غير صحيح.',
  'email-already-in-use': 'هذا البريد مسجّل بالفعل. سجّل الدخول.',
  'weak-password': 'كلمة المرور ضعيفة. استخدم 8 أحرف على الأقل.',
  'user-disabled': 'تم إيقاف هذا الحساب. تواصل مع الإدارة.',
  'too-many-requests': 'محاولات كثيرة. انتظر قليلًا ثم حاول مرة أخرى.',
  'invalid-verification-code': 'رمز التحقق غير صحيح.',
  'session-expired': 'انتهت صلاحية الرمز. اطلب رمزًا جديدًا.',
  'invalid-phone-number': 'رقم الموبايل غير صحيح.',
  'operation-not-allowed': 'طريقة الدخول هذه غير مفعّلة حاليًا.',
};
