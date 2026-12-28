import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../state/session.dart';
import '../shared/account_actions.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';

/// Shown while the account loads. It never waits longer than that.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    if (session.status == SessionStatus.failed) {
      return Scaffold(
        appBar: AppBar(actions: const [SignOutButton()]),
        body: MessageView.error(session.error ?? '', onRetry: session.retry),
      );
    }
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.splashGradient),
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TalabatkLogo(fontSize: 56),
              SizedBox(height: 40),
              SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
            ],
          ),
        ),
      ),
    );
  }
}
