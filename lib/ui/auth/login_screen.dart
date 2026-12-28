import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/di.dart';
import '../../core/env.dart';
import '../../core/local_server.dart';
import '../../core/validators.dart';
import '../../core/theme/app_typography.dart';
import '../../data/auth_repository.dart';
import '../router.dart';
import '../widgets/app_button.dart';
import 'auth_scaffold.dart';

/// One door for everybody. What opens afterwards depends on the account.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registering = false;
  bool _hidden = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final auth = sl<AuthRepository>();
    // The router leaves this screen once the account is loaded.
    if (_registering) {
      await auth.register(_email.text, _password.text);
      if (!AppEnv.isLocal) await auth.sendEmailVerification();
    } else {
      await auth.signIn(_email.text, _password.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showLogo: true,
      title: _registering ? 'إنشاء حساب جديد' : 'أهلًا بك',
      subtitle: _registering ? 'حساب واحد لكل المطاعم والمحلات' : 'سجّل الدخول للمتابعة',
      children: [
        AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              children: [
                TextFormField(
                  key: const Key('email'),
                  controller: _email,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'البريد الإلكتروني',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                  validator: Validators.email,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('password'),
                  controller: _password,
                  obscureText: _hidden,
                  textDirection: TextDirection.ltr,
                  autofillHints: [_registering ? AutofillHints.newPassword : AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _hidden ? 'إظهار' : 'إخفاء',
                      icon: Icon(_hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    ),
                  ),
                  validator: _registering
                      ? Validators.newPassword
                      : (v) => (v ?? '').isEmpty ? 'أدخل كلمة المرور' : null,
                ),
              ],
            ),
          ),
        ),
        if (!_registering)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => context.push(Routes.forgotPassword),
              child: const Text('نسيت كلمة المرور؟'),
            ),
          ),
        const SizedBox(height: 16),
        AppButton(label: _registering ? 'إنشاء الحساب' : 'تسجيل الدخول', onPressed: _submit),
        const SizedBox(height: 12),
        AppButton(
          label: 'الدخول برقم الموبايل',
          icon: Icons.phone_iphone_rounded,
          kind: ButtonKind.outline,
          onPressed: () async => context.push(Routes.phoneLogin),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => setState(() => _registering = !_registering),
          child: Text(_registering ? 'لديك حساب؟ سجّل الدخول' : 'ليس لديك حساب؟ أنشئ حسابًا'),
        ),
        Text('باستخدامك التطبيق أنت توافق على', style: AppTypography.caption, textAlign: TextAlign.center),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(onPressed: () => context.push(Routes.terms), child: const Text('شروط الاستخدام')),
            TextButton(onPressed: () => context.push(Routes.privacy), child: const Text('سياسة الخصوصية')),
          ],
        ),
        if (AppEnv.isLocal)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              'نسخة تجربة محلية • ${LocalServer.host}',
              style: AppTypography.caption,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
