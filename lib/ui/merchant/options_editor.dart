import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../models/catalog.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';

/// The sizes and extras of one product.
class OptionsEditor extends StatelessWidget {
  const OptionsEditor({super.key, required this.groups, required this.onChanged});

  static const maxGroups = 6;

  final List<OptionGroup> groups;
  final ValueChanged<List<OptionGroup>> onChanged;

  Future<void> _edit(BuildContext context, int? index) async {
    final result = await showModalBottomSheet<List<OptionGroup>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _GroupSheet(
        group: index == null ? null : groups[index],
        taken: {
          for (final (i, g) in groups.indexed)
            if (i != index) g.name,
        },
      ),
    );
    if (result == null) return; // closed without saving
    onChanged([
      for (final (i, g) in groups.indexed) ...i == index ? result : [g],
      if (index == null) ...result,
    ]);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionTitle(
        'الأحجام والإضافات',
        trailing: groups.length >= maxGroups
            ? null
            : TextButton.icon(
                onPressed: () => _edit(context, null),
                icon: const Icon(Icons.add_rounded),
                label: const Text('مجموعة'),
              ),
      ),
      if (groups.isEmpty)
        Text('مثل: الحجم (وسط، كبير) أو إضافات (جبنة، صوص).', style: AppTypography.bodySmall),
      for (final (i, g) in groups.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Panel(
            onTap: () => _edit(context, i),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TitleRow(
                  g.name,
                  Pill(g.required ? 'إجباري' : 'اختياري', color: AppColors.textSecondary),
                  style: AppTypography.titleMedium,
                ),
                Text(
                  g.choices.map((c) => c.price > 0 ? '${c.name} +${money(c.price)}' : c.name).join('، '),
                  style: AppTypography.bodySmall,
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _GroupSheet extends StatefulWidget {
  const _GroupSheet({required this.group, required this.taken});

  final OptionGroup? group;

  /// Names of the product's other groups.
  final Set<String> taken;

  @override
  State<_GroupSheet> createState() => _GroupSheetState();
}

class _ChoiceRow {
  _ChoiceRow([OptionChoice? c])
    : name = TextEditingController(text: c?.name),
      price = TextEditingController(
        text: c == null ? '' : c.price.toString().replaceFirst(RegExp(r'\.0$'), ''),
      );

  final TextEditingController name;
  final TextEditingController price;

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class _GroupSheetState extends State<_GroupSheet> {
  static const _maxChoices = 15;

  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.group?.name);
  late bool _required = widget.group?.required ?? true;
  late bool _many = (widget.group?.max ?? 1) > 1;
  late final List<_ChoiceRow> _rows = widget.group == null
      ? [_ChoiceRow(), _ChoiceRow()]
      : [for (final c in widget.group!.choices) _ChoiceRow(c)];

  /// Removed rows are freed with the sheet, after their fields are gone.
  final _removed = <_ChoiceRow>[];

  @override
  void dispose() {
    _name.dispose();
    for (final r in [..._rows, ..._removed]) {
      r.dispose();
    }
    super.dispose();
  }

  String? _validateChoice(_ChoiceRow row, String? value) {
    final problem = Validators.text('الاختيار', max: 40)(value);
    if (problem != null) return problem;
    final same = _rows.where((r) => r.name.text.trim() == value!.trim());
    return same.length > 1 ? 'مكرر' : null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final group = OptionGroup(
      name: _name.text.trim(),
      required: _required,
      max: _many ? _rows.length : 1,
      choices: [
        for (final r in _rows) OptionChoice(r.name.text.trim(), roundMoney(parseNumber(r.price.text) ?? 0)),
      ],
    );
    Navigator.pop(context, [group]);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'اسم المجموعة', hintText: 'الحجم'),
            validator: (v) => widget.taken.contains(v?.trim())
                ? 'هذا الاسم مستخدم في مجموعة أخرى'
                : Validators.text('الاسم', max: 40)(v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('لازم العميل يختار'),
            value: _required,
            onChanged: (v) => setState(() => _required = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('يمكن اختيار أكثر من واحد'),
            value: _many,
            onChanged: (v) => setState(() => _many = v),
          ),
          for (final row in _rows)
            Padding(
              key: ObjectKey(row),
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: row.name,
                      decoration: const InputDecoration(labelText: 'الاختيار'),
                      validator: (v) => _validateChoice(row, v),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: row.price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'يزيد (ج.م)'),
                      validator: (v) => (v ?? '').trim().isEmpty ? null : Validators.amount('السعر')(v),
                    ),
                  ),
                  IconButton(
                    tooltip: 'حذف الاختيار',
                    onPressed: _rows.length == 1
                        ? null
                        : () => setState(() {
                            _rows.remove(row);
                            _removed.add(row);
                          }),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          if (_rows.length < _maxChoices)
            TextButton.icon(
              onPressed: () => setState(() => _rows.add(_ChoiceRow())),
              icon: const Icon(Icons.add_rounded),
              label: const Text('اختيار آخر'),
            ),
          const SizedBox(height: 8),
          AppButton(label: 'تم', onPressed: _save),
          if (widget.group != null)
            TextButton(
              onPressed: () => Navigator.pop(context, const <OptionGroup>[]),
              child: const Text('حذف المجموعة', style: TextStyle(color: AppColors.error)),
            ),
        ],
      ),
    ),
  );
}
