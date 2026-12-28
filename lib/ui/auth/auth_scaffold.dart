import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';

/// The frame shared by every sign-in screen.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.showLogo = false,
    this.canGoBack = true,
    this.actions,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final bool showLogo;
  final bool canGoBack;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showLogo ? null : AppBar(automaticallyImplyLeading: canGoBack, actions: actions),
      body: SafeArea(
        child: PageWidth(
          max: 440,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (showLogo) ...[
                const SizedBox(height: 40),
                const Center(child: TalabatkLogo(fontSize: 44)),
                const SizedBox(height: 32),
              ],
              Text(title, style: AppTypography.headlineLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary)),
              ],
              const SizedBox(height: 24),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}
