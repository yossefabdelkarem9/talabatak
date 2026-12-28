import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/di.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../widgets/app_button.dart';
import 'auth_scaffold.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    await sl<AuthRepository>().sendPasswordReset(_email.text);
    if (mounted) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AuthScaffold(
        title: 'راجع بريدك',
        subtitle: 'لو كان ${_email.text.trim()} مسجّلًا لدينا فستصلك رسالة لتغيير كلمة المرور.',
        children: [AppButton(label: 'العودة لتسجيل الدخول', onPressed: () async => context.pop())],
      );
    }
    return AuthScaffold(
      title: 'نسيت كلمة المرور؟',
      subtitle: 'أدخل بريدك وسنرسل لك رابطًا لتغييرها',
      children: [
        Form(
          key: _form,
          child: TextFormField(
            controller: _email,
            autofocus: true,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
            validator: Validators.email,
          ),
        ),
        const SizedBox(height: 24),
        AppButton(label: 'إرسال الرابط', onPressed: _send),
      ],
    );
  }
}
