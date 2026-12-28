import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../data/auth_repository.dart';
import '../../state/session.dart';
import '../shared/account_actions.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import 'auth_scaffold.dart';

class VerifyEmailScreen extends StatelessWidget {
  const VerifyEmailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final email = sl<AuthRepository>().current?.email ?? '';
    return AuthScaffold(
      canGoBack: false,
      actions: const [SignOutButton()],
      title: 'فعّل بريدك',
      subtitle: 'أرسلنا رابط تفعيل إلى $email. افتحه ثم ارجع هنا.',
      children: [
        AppButton(
          label: 'فتحت الرابط',
          onPressed: () async {
            if (!await sl<Session>().checkEmailVerified()) {
              throw const AppException('لم يتم التفعيل بعد. افتح الرابط في رسالة البريد أولًا.');
            }
          },
        ),
        const SizedBox(height: 12),
        AppButton(
          label: 'إرسال الرابط مرة أخرى',
          kind: ButtonKind.outline,
          onPressed: () async {
            await sl<AuthRepository>().sendEmailVerification();
            if (context.mounted) showMessage(context, 'تم إرسال الرابط');
          },
        ),
      ],
    );
  }
}
