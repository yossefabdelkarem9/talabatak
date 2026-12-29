import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/di.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../data/admin_repository.dart';
import '../../data/catalog_repository.dart';
import '../../models/app_config.dart';
import '../../models/app_user.dart';
import '../../models/catalog.dart';
import '../shared/location_field.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/data_views.dart';
import '../widgets/feedback.dart';
import 'staff_form_screen.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final catalog = sl<CatalogRepository>();
    return PageWidth(
      max: 560,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('الأسعار والحدود', style: AppTypography.headlineSmall),
          const SizedBox(height: 8),
          StreamView<AppConfig>(stream: catalog.watchConfig, builder: (_, c) => _ConfigForm(c)),
          SectionTitle(
            'أقسام التطبيق',
            trailing: TextButton.icon(
              onPressed: () => _editCategory(context, null),
              icon: const Icon(Icons.add_rounded),
              label: const Text('قسم'),
            ),
          ),
          StreamView<List<Category>>(
            stream: catalog.watchAllCategories,
            builder: (context, categories) => Column(
              children: [
                for (final c in categories)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Panel(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      onTap: () => _editCategory(context, c),
                      child: Row(
                        children: [
                          Text(c.icon, style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 12),
                          Expanded(child: Text(c.name, style: AppTypography.titleMedium)),
                          Switch(
                            value: c.isActive,
                            onChanged: (v) => tryAction(
                              context,
                              () => catalog.saveCategory(
                                Category(
                                  id: c.id,
                                  name: c.name,
                                  icon: c.icon,
                                  sortOrder: c.sortOrder,
                                  isActive: v,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SectionTitle('فريق الإدارة'),
          AppButton(
            label: 'إضافة مدير',
            icon: Icons.admin_panel_settings_rounded,
            kind: ButtonKind.outline,
            onPressed: () => Navigator.of(
              context,
            ).push<void>(MaterialPageRoute(builder: (_) => const StaffFormScreen(role: Role.admin))),
          ),
        ],
      ),
    );
  }
}

Future<void> _editCategory(BuildContext context, Category? old) =>
    showDialog<void>(context: context, builder: (_) => _CategoryDialog(old));

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog(this.old);

  final Category? old;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.old?.name);
  late final _icon = TextEditingController(text: widget.old?.icon);
  late final _order = TextEditingController(text: '${widget.old?.sortOrder ?? 99}');

  @override
  void dispose() {
    _name.dispose();
    _icon.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await sl<CatalogRepository>().saveCategory(
      Category(
        id: widget.old?.id ?? '',
        name: _name.text,
        icon: _icon.text,
        sortOrder: parseNumber(_order.text)!.round(),
        isActive: widget.old?.isActive ?? true,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.old == null ? 'قسم جديد' : 'تعديل القسم', style: AppTypography.headlineSmall),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'الاسم'),
              validator: Validators.text('الاسم', min: 2, max: 30),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _icon,
              decoration: const InputDecoration(labelText: 'رمز تعبيري (إيموجي)', hintText: '🍔'),
              validator: Validators.text('الرمز', max: 8),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _order,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'الترتيب'),
              validator: Validators.amount('الترتيب', max: 999),
            ),
            const SizedBox(height: 16),
            AppButton(label: 'حفظ', onPressed: _save),
          ],
        ),
      ),
    ),
  );
}

class _ConfigForm extends StatefulWidget {
  const _ConfigForm(this.config);

  final AppConfig config;

  @override
  State<_ConfigForm> createState() => _ConfigFormState();
}

class _ConfigFormState extends State<_ConfigForm> {
  final _form = GlobalKey<FormState>();
  late final AppConfig _c = widget.config;

  /// key on the server → (label, controller, smallest, largest).
  late final _fields = {
    'baseDeliveryFee': ('رسوم التوصيل الأساسية (ج.م)', _text(_c.baseDeliveryFee), 0.0, 1000.0),
    'storesInBaseFee': ('عدد المتاجر داخل الرسوم الأساسية', _text(_c.storesInBaseFee), 1.0, 10.0),
    'extraStoreFee': ('كل متجر إضافي (ج.م)', _text(_c.extraStoreFee), 0.0, 1000.0),
    'commissionPercent': ('عمولة التطبيق من المتجر %', _text(_c.commissionPercent), 0.0, 100.0),
    'driverSharePercent': ('نصيب السائق من التوصيل %', _text(_c.driverSharePercent), 0.0, 100.0),
    'maxStoresPerOrder': ('أقصى عدد متاجر في الطلب', _text(_c.maxStoresPerOrder), 1.0, 10.0),
    'maxActiveOrdersPerCustomer': (
      'أقصى طلبات جارية للعميل',
      _text(_c.maxActiveOrdersPerCustomer),
      1.0,
      20.0,
    ),
    'serviceRadiusKm': (
      'نطاق التوصيل حول المركز بالكيلومتر (0 = بلا حد)',
      _text(_c.serviceRadiusKm),
      0.0,
      500.0,
    ),
    'minBuild': ('أقل نسخة مسموحة من التطبيق (0 = الكل)', _text(_c.minBuild), 0.0, 1000000.0),
  };

  late LatLng _centre = LatLng(_c.serviceLatitude, _c.serviceLongitude);
  late bool _accepting = _c.acceptingOrders;
  late final _closed = TextEditingController(text: _c.closedMessage);
  late final _support = TextEditingController(text: localPhone(_c.supportPhone));

  static TextEditingController _text(num n) =>
      TextEditingController(text: n.toString().replaceFirst(RegExp(r'\.0$'), ''));

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.$2.dispose();
    }
    _closed.dispose();
    _support.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await sl<AdminRepository>().saveConfig({
      for (final MapEntry(:key, :value) in _fields.entries) key: parseNumber(value.$2.text),
      'serviceLatitude': _centre.latitude,
      'serviceLongitude': _centre.longitude,
      'acceptingOrders': _accepting,
      'closedMessage': _closed.text.trim(),
      'supportPhone': normalizePhone(_support.text) ?? '',
    });
    if (mounted) showMessage(context, 'تم الحفظ. يُطبَّق على الطلبات الجديدة.');
  }

  @override
  Widget build(BuildContext context) => Panel(
    child: Form(
      key: _form,
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('استقبال الطلبات', style: AppTypography.titleMedium),
            subtitle: const Text('أوقفه لمنع أي طلب جديد من كل المتاجر'),
            value: _accepting,
            onChanged: (v) => setState(() => _accepting = v),
          ),
          if (!_accepting)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TextFormField(
                controller: _closed,
                decoration: const InputDecoration(labelText: 'رسالة للعملاء (اختياري)'),
                validator: Validators.text('الرسالة', min: 0),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: TextFormField(
              controller: _support,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم خدمة العملاء'),
              validator: (v) => (v ?? '').trim().isEmpty ? null : Validators.phone(v),
            ),
          ),
          for (final MapEntry(key: name, value: (label, controller, min, max)) in _fields.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: TextFormField(
                key: Key(name),
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: label),
                validator: Validators.amount('القيمة', min: min, max: max),
              ),
            ),
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('مركز منطقة التوصيل', style: AppTypography.titleMedium),
          ),
          const SizedBox(height: 8),
          LocationField(point: _centre, onChanged: (p) => setState(() => _centre = p)),
          const SizedBox(height: 14),
          Text(
            'التغيير يؤثر على كل العملاء والسائقين فورًا.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.warning),
          ),
          const SizedBox(height: 12),
          AppButton(label: 'حفظ الإعدادات', onPressed: _save),
        ],
      ),
    ),
  );
}
