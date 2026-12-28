import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/validators.dart';
import '../../data/admin_repository.dart';
import '../../data/catalog_repository.dart';
import '../../models/app_user.dart';
import '../../models/catalog.dart';
import '../shared/location_field.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';

/// Creates the sign-in account of a store owner, a driver or another admin.
class StaffFormScreen extends StatefulWidget {
  const StaffFormScreen({super.key, required this.role});

  final Role role;

  @override
  State<StaffFormScreen> createState() => _StaffFormScreenState();
}

class _StaffFormScreenState extends State<StaffFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _storeName = TextEditingController();
  final _address = TextEditingController();
  String? _category;
  LatLng? _point;

  bool get _isStore => widget.role == Role.merchant;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password, _storeName, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_isStore && _point == null) throw const AppException('حدّد موقع المتجر على الخريطة.');
    await sl<AdminRepository>().createStaff(
      NewStaff(
        role: widget.role,
        name: _name.text.trim(),
        phone: normalizePhone(_phone.text)!,
        email: _email.text.trim(),
        password: _password.text,
        storeName: _storeName.text.trim(),
        categoryId: _category ?? '',
        address: _address.text.trim(),
        latitude: _point?.latitude,
        longitude: _point?.longitude,
      ),
    );
    if (!mounted) return;
    showMessage(context, 'تم إنشاء الحساب. سلّم البريد وكلمة المرور لصاحبه.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (widget.role) {
          Role.merchant => 'متجر جديد',
          Role.driver => 'سائق جديد',
          _ => 'مدير جديد',
        }),
      ),
      body: PageWidth(
        max: 560,
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                key: const Key('staff-name'),
                controller: _name,
                decoration: InputDecoration(labelText: _isStore ? 'اسم صاحب المتجر' : 'الاسم'),
                validator: Validators.name,
              ),
              gap,
              TextFormField(
                key: const Key('staff-phone'),
                controller: _phone,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'رقم الموبايل'),
                validator: Validators.phone,
              ),
              gap,
              TextFormField(
                key: const Key('staff-email'),
                controller: _email,
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'البريد الإلكتروني للدخول'),
                validator: Validators.email,
              ),
              gap,
              TextFormField(
                key: const Key('staff-password'),
                controller: _password,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'كلمة المرور'),
                validator: Validators.newPassword,
              ),
              if (_isStore) ...[
                const SectionTitle('بيانات المتجر'),
                TextFormField(
                  controller: _storeName,
                  decoration: const InputDecoration(labelText: 'اسم المتجر'),
                  validator: Validators.text('اسم المتجر', min: 2, max: 60),
                ),
                gap,
                StreamView<List<Category>>(
                  stream: sl<CatalogRepository>().watchCategories,
                  builder: (_, categories) => DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'القسم'),
                    items: [
                      for (final c in categories)
                        DropdownMenuItem(value: c.id, child: Text('${c.icon} ${c.name}')),
                    ],
                    onChanged: (v) => _category = v,
                    validator: (v) => v == null ? 'اختر القسم' : null,
                  ),
                ),
                gap,
                TextFormField(
                  controller: _address,
                  decoration: const InputDecoration(labelText: 'العنوان'),
                  validator: Validators.text('العنوان', min: 2),
                ),
                gap,
                LocationField(point: _point, onChanged: (p) => setState(() => _point = p)),
              ],
              const SizedBox(height: 24),
              AppButton(label: 'إنشاء الحساب', onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
