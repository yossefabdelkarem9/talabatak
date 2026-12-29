import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/di.dart';
import '../../core/validators.dart';
import '../../data/catalog_repository.dart';
import '../../data/image_repository.dart';
import '../../models/catalog.dart';
import '../shared/photo_field.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/feedback.dart';
import 'options_editor.dart';

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({
    super.key,
    required this.store,
    required this.nextOrder,
    this.product,
    this.section = '',
    this.copyOf,
  });

  final Store store;
  final Product? product;
  final String section;
  final int nextOrder;

  /// Start a new product with the details of this one.
  final Product? copyOf;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  final _catalog = sl<CatalogRepository>();
  final _images = sl<ImageRepository>();
  late final Product? _old = widget.product;

  /// What the fields start with.
  late final Product? _from = _old ?? widget.copyOf;

  late final _name = TextEditingController(text: _from?.name);
  late final _description = TextEditingController(text: _from?.description);
  late final _price = TextEditingController(text: _number(_from?.price));
  late final _offer = TextEditingController(text: _number(_from?.discountPrice));
  late String _section = _from?.section ?? widget.section;
  late bool _available = _old?.isAvailable ?? true;
  late String _imageUrl = _old?.imageUrl ?? '';
  late List<OptionGroup> _options = _from?.options ?? const [];
  XFile? _photo;

  static String _number(double? n) => n == null ? '' : n.toString().replaceFirst(RegExp(r'\.0$'), '');

  @override
  void dispose() {
    for (final c in [_name, _description, _price, _offer]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validateOffer(String? value) {
    if ((value ?? '').trim().isEmpty) return null;
    final offer = parseNumber(value);
    final price = parseNumber(_price.text);
    if (offer == null || offer <= 0) return 'السعر غير صحيح';
    return price != null && offer >= price ? 'يجب أن يكون أقل من السعر الأصلي' : null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final oldImage = _old?.imageUrl ?? '';
    if (_photo != null) {
      _imageUrl = await _images.uploadStore(widget.store.id, _photo!);
      _photo = null; // a retry must not upload it again
    }
    await _catalog.saveProduct(
      widget.store.id,
      Product(
        id: _old?.id ?? '',
        name: _name.text,
        description: _description.text,
        price: parseNumber(_price.text)!,
        discountPrice: parseNumber(_offer.text),
        section: _section,
        imageUrl: _imageUrl,
        isAvailable: _available,
        sortOrder: _old?.sortOrder ?? widget.nextOrder,
        options: _options,
      ),
    );
    if (oldImage != _imageUrl) await _images.deleteUrl(oldImage);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final yes = await confirm(context, title: 'حذف «${_old!.name}»؟', action: 'حذف', danger: true);
    if (!yes) return;
    await _catalog.deleteProduct(widget.store.id, _old.id);
    await _images.deleteUrl(_old.imageUrl);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final sections = widget.store.sections;
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(title: Text(_old == null ? 'صنف جديد' : 'تعديل الصنف')),
      body: PageWidth(
        max: 560,
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PhotoField(
                url: _imageUrl,
                file: _photo,
                onPicked: (f) => setState(() => _photo = f),
                onRemoved: () => setState(() {
                  _photo = null;
                  _imageUrl = '';
                }),
              ),
              gap,
              TextFormField(
                key: const Key('product-name'),
                controller: _name,
                decoration: const InputDecoration(labelText: 'اسم الصنف'),
                validator: Validators.text('الاسم', max: 80),
              ),
              gap,
              TextFormField(
                controller: _description,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(labelText: 'الوصف (اختياري)'),
                validator: Validators.text('الوصف', min: 0, max: 500),
              ),
              gap,
              DropdownButtonFormField<String>(
                initialValue: sections.contains(_section) ? _section : '',
                decoration: const InputDecoration(labelText: 'القسم'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('بدون قسم')),
                  for (final s in sections) DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (v) => setState(() => _section = v ?? ''),
              ),
              gap,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextFormField(
                      key: const Key('product-price'),
                      controller: _price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'السعر (ج.م)'),
                      validator: Validators.amount('السعر', min: 0.01),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      key: const Key('product-offer'),
                      controller: _offer,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'سعر العرض',
                        helperText: 'اتركه فارغًا بدون عرض',
                      ),
                      validator: _validateOffer,
                    ),
                  ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('متاح للطلب'),
                value: _available,
                onChanged: (v) => setState(() => _available = v),
              ),
              OptionsEditor(groups: _options, onChanged: (g) => setState(() => _options = g)),
              const SizedBox(height: 24),
              AppButton(label: 'حفظ', onPressed: _save),
              if (_old != null) ...[
                gap,
                AppButton(
                  label: 'نسخ كصنف جديد',
                  icon: Icons.copy_rounded,
                  kind: ButtonKind.outline,
                  onPressed: () async => Navigator.of(context).pushReplacement<void, void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ProductFormScreen(store: widget.store, nextOrder: widget.nextOrder, copyOf: _old),
                    ),
                  ),
                ),
                gap,
                AppButton(label: 'حذف الصنف', kind: ButtonKind.danger, onPressed: _delete),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
