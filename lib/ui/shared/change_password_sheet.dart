import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../data/auth_repository.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';

Future<void> showChangePassword(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _ChangePassword(),
);

class _ChangePassword extends StatefulWidget {
  const _ChangePassword();

  @override
  State<_ChangePassword> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends State<_ChangePassword> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    try {
      await sl<AuthRepository>().changePassword(_current.text, _next.text);
    } on AppException catch (e) {
      if (e.code == 'invalid-credential' || e.code == 'wrong-password') {
        throw const AppException('كلمة المرور الحالية غير صحيحة.');
      }
      rethrow;
    }
    if (!mounted) return;
    showMessage(context, 'تم تغيير كلمة المرور');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('تغيير كلمة المرور', style: AppTypography.headlineSmall),
          const SizedBox(height: 16),
          TextFormField(
            controller: _current,
            obscureText: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'كلمة المرور الحالية'),
            validator: Validators.text('كلمة المرور الحالية', max: 100),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _next,
            obscureText: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة'),
            validator: Validators.newPassword,
          ),
          const SizedBox(height: 16),
          AppButton(label: 'تغيير', onPressed: _save),
        ],
      ),
    ),
  );
}
