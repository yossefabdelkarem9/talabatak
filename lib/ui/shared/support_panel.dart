import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/live_config.dart';
import '../widgets/common.dart';
import '../widgets/maps.dart';

/// Call or WhatsApp the platform. Hidden until the admin sets a number.
class SupportPanel extends StatelessWidget {
  const SupportPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final phone = context.select<LiveConfig, String>((c) => c.value.supportPhone);
    if (phone.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        child: ContactRow(icon: Icons.support_agent_rounded, name: 'خدمة العملاء', phone: phone),
      ),
    );
  }
}
