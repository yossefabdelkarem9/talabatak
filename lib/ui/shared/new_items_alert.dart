import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/feedback.dart';

/// Vibrates and shows a message when a live list gains something new, so a
/// store or driver with the app open never misses an order.
class NewItemsAlert extends StatefulWidget {
  const NewItemsAlert({super.key, required this.ids, required this.message, required this.child});

  final Set<String> ids;
  final String message;
  final Widget child;

  @override
  State<NewItemsAlert> createState() => _NewItemsAlertState();
}

class _NewItemsAlertState extends State<NewItemsAlert> {
  @override
  void didUpdateWidget(NewItemsAlert old) {
    super.didUpdateWidget(old);
    if (widget.ids.difference(old.ids).isEmpty) return;
    HapticFeedback.vibrate();
    SystemSound.play(SystemSoundType.alert);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showMessage(context, widget.message);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
