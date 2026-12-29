import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../models/catalog.dart';
import '../widgets/common.dart';

/// A required single choice starts on its first answer.
List<Selection> firstSelection(Product product) => [
  for (final g in product.options)
    if (g.required && g.max == 1 && g.choices.isNotEmpty) (group: g.name, choice: g.choices.first.name),
];

/// The sizes and extras of a product.
class OptionsPicker extends StatelessWidget {
  const OptionsPicker({super.key, required this.product, required this.selection, required this.onChanged});

  final Product product;
  final List<Selection> selection;
  final ValueChanged<List<Selection>> onChanged;

  void _toggle(OptionGroup group, OptionChoice choice) {
    final Selection answer = (group: group.name, choice: choice.name);
    final others = selection.where((s) => s.group != group.name);
    final mine = selection.where((s) => s.group == group.name).toList();
    if (group.max == 1) {
      onChanged([...others, if (group.required || !mine.contains(answer)) answer]);
    } else if (mine.remove(answer)) {
      onChanged([...others, ...mine]);
    } else if (mine.length < group.max) {
      onChanged([...others, ...mine, answer]);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final group in product.options) ...[
        SectionTitle(
          group.name,
          trailing: Pill(
            group.required
                ? 'مطلوب'
                : group.max > 1
                ? 'حتى ${group.max}'
                : 'اختياري',
            color: group.required ? AppColors.warning : AppColors.textSecondary,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final c in group.choices)
              ChoiceChip(
                label: Text(c.price > 0 ? '${c.name} +${money(c.price)}' : c.name),
                selected: selection.contains((group: group.name, choice: c.name)),
                onSelected: (_) => _toggle(group, c),
              ),
          ],
        ),
      ],
    ],
  );
}
