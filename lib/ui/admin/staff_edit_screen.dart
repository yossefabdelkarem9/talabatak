import 'package:flutter/material.dart';

import '../../core/di.dart';
import '../../core/errors.dart';
import '../../core/validators.dart';
import '../../data/admin_repository.dart';
import '../../data/catalog_repository.dart';
import '../../models/app_user.dart';
import '../../models/catalog.dart';
import '../shared/reviews_screen.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';

/// Corrects the account of a driver or a store owner. The store's own page is
/// edited by its owner; the admin only decides the categories it is listed in.
class StaffEditScreen extends StatelessWidget {
  const StaffEditScreen({super.key, required this.uid, this.store});

  final String uid;
  final Store? store;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(store?.name ?? 'بيانات السائق')),
    body: StreamView<AppUser?>(
      stream: () => sl<AdminRepository>().user(uid).asStream(),
      builder: (_, user) => user == null
          ? const MessageView(icon: Icons.person_off_rounded, title: 'الحساب غير موجود')
          : _Form(user: user, store: store),
    ),
  );
}

class _Form extends StatefulWidget {
  const _Form({required this.user, required this.store});

  final AppUser user;
  final Store? store;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone = TextEditingController(text: localPhone(widget.user.phone));
  final _password = TextEditingController();
  late final Set<String> _categories = {...?widget.store?.categoryIds};

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (widget.store != null && _categories.isEmpty) throw const AppException('اختر قسمًا واحدًا على الأقل.');
    await sl<AdminRepository>().updateStaff(
      uid: widget.user.uid,
      name: _name.text.trim(),
      phone: normalizePhone(_phone.text)!,
      password: _password.text,
      categoryIds: widget.store == null ? null : _categories.toList(),
    );
    if (!mounted) return;
    showMessage(context, 'تم الحفظ');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    final store = widget.store;
    return PageWidth(
      max: 560,
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            InfoRow('بريد الدخول', widget.user.email),
            gap,
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'الاسم'),
              validator: Validators.name,
            ),
            gap,
            TextFormField(
              controller: _phone,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم الموبايل'),
              validator: Validators.phone,
            ),
            gap,
            TextFormField(
              controller: _password,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                labelText: 'كلمة مرور جديدة',
                helperText: 'اتركها فارغة إذا لم ينسها. تغييرها يخرجه من كل أجهزته.',
                helperMaxLines: 2,
              ),
              validator: (v) => (v ?? '').isEmpty ? null : Validators.newPassword(v),
            ),
            if (store != null) ...[
              const SectionTitle('يظهر في أقسام'),
              StreamView<List<Category>>(
                stream: sl<CatalogRepository>().watchAllCategories,
                builder: (_, categories) => Wrap(
                  spacing: 8,
                  children: [
                    for (final c in categories)
                      FilterChip(
                        label: Text('${c.icon} ${c.name}'),
                        selected: _categories.contains(c.id),
                        onSelected: (on) =>
                            setState(() => on ? _categories.add(c.id) : _categories.remove(c.id)),
                      ),
                  ],
                ),
              ),
              gap,
              AppButton(
                label: 'تقييمات العملاء (${store.reviewsCount})',
                icon: Icons.star_rounded,
                kind: ButtonKind.outline,
                onPressed: () => ReviewsScreen.open(context, store),
              ),
            ],
            const SizedBox(height: 24),
            AppButton(label: 'حفظ', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
