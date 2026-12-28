import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/env.dart';
import '../../core/errors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../widgets/app_button.dart';
import 'auth_scaffold.dart';

/// Phone number, then the code from the SMS, on one screen.
class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  static const _wait = 60;

  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _verificationId;
  int _seconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_verificationId == null && !_form.currentState!.validate()) return;
    final id = await sl<AuthRepository>().sendSmsCode(normalizePhone(_phone.text)!);
    if (!mounted || id == null) return;
    _timer?.cancel();
    setState(() {
      _verificationId = id;
      _seconds = _wait;
      _code.clear();
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _seconds--);
      if (_seconds <= 0) t.cancel();
    });
  }

  Future<void> _confirm() async {
    final code = westernDigits(_code.text).trim();
    if (code.length != 6) throw const AppException('الرمز مكوّن من 6 أرقام.');
    await sl<AuthRepository>().confirmSmsCode(_verificationId!, code);
  }

  @override
  Widget build(BuildContext context) {
    final sent = _verificationId != null;
    return AuthScaffold(
      title: sent ? 'أدخل رمز التحقق' : 'رقم موبايلك',
      subtitle: sent ? 'أرسلنا رمزًا إلى ${_phone.text}' : 'سنرسل لك رمزًا في رسالة قصيرة',
      children: [
        if (!sent)
          Form(
            key: _form,
            child: TextFormField(
              controller: _phone,
              autofocus: true,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الموبايل',
                hintText: '01XXXXXXXXX',
                prefixIcon: Icon(Icons.phone_rounded),
              ),
              validator: Validators.phone,
            ),
          )
        else
          TextField(
            controller: _code,
            autofocus: true,
            maxLength: 6,
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            style: AppTypography.displaySmall.copyWith(letterSpacing: 8),
            decoration: const InputDecoration(counterText: '', hintText: '••••••'),
          ),
        const SizedBox(height: 24),
        AppButton(label: sent ? 'تأكيد' : 'إرسال الرمز', onPressed: sent ? _confirm : _send),
        if (sent) ...[
          const SizedBox(height: 12),
          AppButton(
            label: _seconds > 0 ? 'إعادة الإرسال بعد $_seconds ث' : 'إعادة إرسال الرمز',
            kind: ButtonKind.outline,
            onPressed: _seconds > 0 ? null : _send,
          ),
          TextButton(
            onPressed: () => setState(() => _verificationId = null),
            child: const Text('تغيير الرقم'),
          ),
        ],
        if (AppEnv.isLocal)
          Text(
            'في النسخة المحلية لا تُرسل رسائل حقيقية؛ الرمز يظهر في نافذة السيرفر على الكمبيوتر.',
            style: AppTypography.bodySmall,
          ),
      ],
    );
  }
}
