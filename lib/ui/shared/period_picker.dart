import 'package:flutter/material.dart';

enum Period {
  today('اليوم', 1),
  week('آخر 7 أيام', 7),
  month('آخر 30 يومًا', 30),
  quarter('آخر 90 يومًا', 90);

  const Period(this.label, this.days);

  final String label;
  final int days;
}

/// Chooses a period and shows [builder] for it.
class PeriodPicker extends StatefulWidget {
  const PeriodPicker({super.key, required this.builder});

  final Widget Function(BuildContext context, Period period) builder;

  @override
  State<PeriodPicker> createState() => _PeriodPickerState();
}

class _PeriodPickerState extends State<PeriodPicker> {
  Period _period = Period.today;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 8,
        children: [
          for (final p in Period.values)
            ChoiceChip(
              label: Text(p.label),
              selected: p == _period,
              onSelected: (_) => setState(() => _period = p),
            ),
        ],
      ),
      const SizedBox(height: 8),
      widget.builder(context, _period),
    ],
  );
}
