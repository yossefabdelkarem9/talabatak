import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../data/auth_repository.dart';
import '../../data/push.dart';
import '../../state/driver_tracker.dart';
import '../widgets/feedback.dart';

Future<void> signOut() async {
  await sl<DriverTracker>().follow(null);
  await sl<Push>().forget();
  await sl<AuthRepository>().signOut();
}

class SignOutButton extends StatelessWidget {
  const SignOutButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'تسجيل الخروج',
        icon: const Icon(Icons.logout_rounded),
        onPressed: () async {
          if (await confirm(context, title: 'تسجيل الخروج؟', action: 'خروج') && context.mounted) {
            await tryAction(context, signOut);
          }
        },
      );
}
