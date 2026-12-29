import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/validators.dart';
import '../../models/address.dart';
import '../../state/address_book.dart';
import '../../state/live_config.dart';
import '../shared/location_field.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';

/// Adds an address, or edits [address] when given.
class AddressFormScreen extends StatefulWidget {
  const AddressFormScreen({super.key, this.address});

  final Address? address;

  @override
  State<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends State<AddressFormScreen> {
  static const _labels = ['المنزل', 'العمل', 'أخرى'];

  final _form = GlobalKey<FormState>();
  late final Address? _old = widget.address;
  late String _label = _old == null || _old.label.isEmpty ? _labels.first : _old.label;
  late LatLng? _point = _old == null ? null : LatLng(_old.latitude, _old.longitude);
  late bool _default = _old?.isDefault ?? false;

  late final _line = TextEditingController(text: _old?.line);
  late final _area = TextEditingController(text: _old?.area);
  late final _city = TextEditingController(text: _old?.city);
  late final _building = TextEditingController(text: _old?.building);
  late final _floor = TextEditingController(text: _old?.floor);
  late final _apartment = TextEditingController(text: _old?.apartment);
  late final _landmark = TextEditingController(text: _old?.landmark);
  late final _instructions = TextEditingController(text: _old?.instructions);

  @override
  void dispose() {
    for (final c in [_line, _area, _city, _building, _floor, _apartment, _landmark, _instructions]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final point = _point;
    if (point == null) throw const AppException('حدّد موقعك على الخريطة ليصل إليك السائق.');
    if (!context.read<LiveConfig>().value.serves(point.latitude, point.longitude)) {
      throw const AppException('المكان على الخريطة خارج نطاق التوصيل. عدّل مكان الدبوس.');
    }
    await sl<AddressBook>().save(
      Address(
        id: _old?.id ?? '',
        label: _label,
        line: _line.text.trim(),
        area: _area.text.trim(),
        city: _city.text.trim(),
        building: _building.text.trim(),
        floor: _floor.text.trim(),
        apartment: _apartment.text.trim(),
        landmark: _landmark.text.trim(),
        instructions: _instructions.text.trim(),
        latitude: point.latitude,
        longitude: point.longitude,
        isDefault: _default,
      ),
    );
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController c, String label, {bool required = false, int max = 60}) =>
        TextFormField(
          controller: c,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: required ? label : '$label (اختياري)'),
          validator: Validators.text(label, min: required ? 2 : 0, max: max),
        );
    const gap = SizedBox(height: 14);

    return Scaffold(
      appBar: AppBar(title: Text(_old == null ? 'عنوان جديد' : 'تعديل العنوان')),
      body: PageWidth(
        max: 560,
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              LocationField(point: _point, onChanged: (p) => setState(() => _point = p)),
              gap,
              Wrap(
                spacing: 8,
                children: [
                  for (final l in {..._labels, _label})
                    ChoiceChip(
                      label: Text(l),
                      selected: _label == l,
                      onSelected: (_) => setState(() => _label = l),
                    ),
                ],
              ),
              gap,
              field(_line, 'الشارع', required: true, max: 200),
              gap,
              field(_area, 'المنطقة', required: true),
              gap,
              field(_city, 'المدينة', required: true),
              gap,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (c, label) in [(_building, 'العمارة'), (_floor, 'الدور'), (_apartment, 'الشقة')])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: TextFormField(
                          controller: c,
                          decoration: InputDecoration(labelText: label),
                          validator: Validators.text(label, min: 0, max: 20),
                        ),
                      ),
                    ),
                ],
              ),
              gap,
              field(_landmark, 'علامة مميزة', max: 100),
              gap,
              field(_instructions, 'تعليمات للسائق', max: 200),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('العنوان الأساسي'),
                value: _default,
                // The default can only move to another address, not vanish.
                onChanged: _old?.isDefault ?? false ? null : (v) => setState(() => _default = v),
              ),
              gap,
              AppButton(label: 'حفظ العنوان', onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
