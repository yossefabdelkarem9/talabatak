import 'package:flutter/material.dart';

import '../shared/account_actions.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const Expanded(
              child: MessageView(
                icon: Icons.block_rounded,
                title: 'تم إيقاف هذا الحساب',
                message: 'تواصل مع الإدارة لمعرفة السبب.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: AppButton(label: 'تسجيل الخروج', kind: ButtonKind.outline, onPressed: signOut),
            ),
          ],
        ),
      ),
    );
  }
}
