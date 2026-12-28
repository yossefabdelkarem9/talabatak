import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/env.dart';
import '../../state/live_config.dart';
import '../widgets/common.dart';

/// Covers the whole app when the admin retired this version of it.
class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final minBuild = context.select<LiveConfig, int>((c) => c.value.minBuild);
    if (AppEnv.buildNumber >= minBuild) return child;
    return const Scaffold(
      body: MessageView(
        icon: Icons.system_update_rounded,
        title: 'يلزم تحديث التطبيق',
        message: 'هذه النسخة قديمة. حدّث التطبيق من المتجر لتكمل الاستخدام.',
      ),
    );
  }
}
