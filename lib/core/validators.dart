/// Form validators. Each returns an Arabic message, or null when valid.
abstract final class Validators {
  /// Accepts 01XXXXXXXXX in Arabic or Western digits, with or without +20.
  static String? phone(String? value) =>
      normalizePhone(value) == null ? 'أدخل رقم موبايل مصري صحيح (01XXXXXXXXX)' : null;

  static String? email(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(value?.trim() ?? '')
      ? null
      : 'أدخل بريدًا إلكترونيًا صحيحًا';

  static String? newPassword(String? value) =>
      (value ?? '').length < 8 ? 'كلمة المرور 8 أحرف على الأقل' : null;

  static String? name(String? value) {
    final length = (value ?? '').trim().length;
    return length < 2 || length > 50 ? 'أدخل اسمًا من 2 إلى 50 حرفًا' : null;
  }

  static String? Function(String?) text(String label, {int min = 1, int max = 200}) => (value) {
    final length = (value ?? '').trim().length;
    if (length < min) return '$label مطلوب';
    return length > max ? '$label طويل جدًا' : null;
  };

  static String? Function(String?) amount(String label, {double min = 0, double max = 100000}) => (value) {
    final n = parseNumber(value);
    if (n == null) return 'أدخل $label';
    return n < min || n > max ? '$label غير صحيح' : null;
  };
}

/// Arabic keyboards type ٠١٢; everything we store uses 0-9.
String westernDigits(String value) =>
    value.replaceAllMapped(RegExp('[٠-٩۰-۹]'), (m) => ((m[0]!.codeUnitAt(0)) & 0xF).toString());

double? parseNumber(String? value) {
  final n = double.tryParse(westernDigits(value ?? '').replaceAll('٫', '.').trim());
  return n != null && n.isFinite ? n : null; // "NaN" would parse otherwise
}

/// Returns +201XXXXXXXXX, or null when it is not an Egyptian mobile number.
String? normalizePhone(String? value) {
  var digits = westernDigits(value ?? '').replaceAll(RegExp(r'[\s\-()]'), '');
  digits = digits.replaceFirst(RegExp(r'^(\+20|0020|20)'), '');
  if (!digits.startsWith('0')) digits = '0$digits';
  return RegExp(r'^01[0125]\d{8}$').hasMatch(digits) ? '+2$digits' : null;
}

/// +2010… → 010…, the form people recognise.
String localPhone(String? value) => (value ?? '').replaceFirst(RegExp(r'^\+2(?=0)'), '');
