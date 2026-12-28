import 'dart:async';

import 'package:flutter/material.dart';

/// Rebuilds every half minute, for texts that depend on the clock
/// ("waiting for 6 minutes") while no data changes.
class MinuteBuilder extends StatefulWidget {
  const MinuteBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<MinuteBuilder> createState() => _MinuteBuilderState();
}

class _MinuteBuilderState extends State<MinuteBuilder> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, DateTime.now());
}
