import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_typography.dart';
import '../../models/catalog.dart';
import '../widgets/common.dart';

/// Working days and hours. Off = the store follows only its open switch.
class HoursField extends StatelessWidget {
  const HoursField({super.key, required this.hours, required this.onChanged});

  final WorkingHours? hours;
  final ValueChanged<WorkingHours?> onChanged;

  /// Saturday first, as the week is written in Egypt.
  static const _days = [
    (6, 'السبت'),
    (0, 'الأحد'),
    (1, 'الاثنين'),
    (2, 'الثلاثاء'),
    (3, 'الأربعاء'),
    (4, 'الخميس'),
    (5, 'الجمعة'),
  ];

  Future<void> _pick(BuildContext context, WorkingHours h, {required bool from}) async {
    final old = from ? h.from : h.to;
    final t = await showTimePicker(
      context: context,
      helpText: from ? 'يفتح الساعة' : 'يغلق الساعة',
      initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60),
    );
    if (t == null) return;
    final minutes = t.hour * 60 + t.minute;
    onChanged(WorkingHours(from: from ? minutes : h.from, to: from ? h.to : minutes, days: h.days));
  }

  @override
  Widget build(BuildContext context) {
    final h = hours;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('مواعيد عمل ثابتة', style: AppTypography.titleMedium),
            subtitle: const Text('خارجها يظهر المتجر مغلقًا تلقائيًا'),
            value: h != null,
            onChanged: (on) => onChanged(
              on ? const WorkingHours(from: 10 * 60, to: 23 * 60, days: WorkingHours.allDays) : null,
            ),
          ),
          if (h != null) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(context, h, from: true),
                    child: Text('من ${clock(h.from)}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(context, h, from: false),
                    child: Text('إلى ${clock(h.to)}'),
                  ),
                ),
              ],
            ),
            if (h.from == h.to)
              Text('مفتوح 24 ساعة في أيام العمل', style: AppTypography.bodySmall)
            else if (h.to < h.from)
              Text('يغلق في اليوم التالي', style: AppTypography.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final (day, name) in _days)
                  FilterChip(
                    label: Text(name),
                    selected: h.days.contains(day),
                    onSelected: (on) {
                      final days = {...h.days};
                      on ? days.add(day) : days.remove(day);
                      // A store that never opens should use the switch instead.
                      if (days.isNotEmpty) onChanged(WorkingHours(from: h.from, to: h.to, days: days));
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
