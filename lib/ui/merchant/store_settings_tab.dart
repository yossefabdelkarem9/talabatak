import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../core/di.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import '../../data/catalog_repository.dart';
import '../../data/image_repository.dart';
import '../../models/catalog.dart';
import '../shared/location_field.dart';
import '../shared/photo_field.dart';
import '../shared/reviews_screen.dart';
import '../widgets/app_button.dart';
import '../widgets/common.dart';
import '../widgets/feedback.dart';
import 'hours_field.dart';

/// Everything the owner decides about the store itself.
class StoreSettingsTab extends StatefulWidget {
  const StoreSettingsTab({super.key, required this.store});

  final Store store;

  @override
  State<StoreSettingsTab> createState() => _StoreSettingsTabState();
}

class _StoreSettingsTabState extends State<StoreSettingsTab> {
  final _form = GlobalKey<FormState>();
  final _images = sl<ImageRepository>();
  late final _store = widget.store;

  late final _name = TextEditingController(text: _store.name);
  late final _description = TextEditingController(text: _store.description);
  late final _address = TextEditingController(text: _store.address);
  late final _phone = TextEditingController(text: localPhone(_store.phone));
  late final _minimum = TextEditingController(text: _store.minimumOrder.toStringAsFixed(0));
  late final _minutes = TextEditingController(text: '${_store.minutes}');
  late LatLng _point = LatLng(_store.latitude, _store.longitude);
  late WorkingHours? _hours = _store.hours;
  late String _logoUrl = _store.logo;
  late String _coverUrl = _store.cover;
  XFile? _logo;
  XFile? _cover;

  @override
  void dispose() {
    for (final c in [_name, _description, _address, _phone, _minimum, _minutes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final replaced = [widget.store.logo, widget.store.cover];
    if (_logo != null) {
      _logoUrl = await _images.uploadStore(_store.id, _logo!);
      _logo = null;
    }
    if (_cover != null) {
      _coverUrl = await _images.uploadStore(_store.id, _cover!);
      _cover = null;
    }
    await sl<CatalogRepository>().updateStore(_store.id, {
      'storeName': _name.text.trim(),
      'description': _description.text.trim(),
      'address': _address.text.trim(),
      'phone': normalizePhone(_phone.text),
      'minimumOrder': parseNumber(_minimum.text),
      'estimatedDeliveryMinutes': parseNumber(_minutes.text)!.round(),
      'hours': _hours?.toJson(),
      'latitude': _point.latitude,
      'longitude': _point.longitude,
      'logo': _logoUrl,
      'coverImage': _coverUrl,
    });
    for (final url in replaced) {
      if (url != _logoUrl && url != _coverUrl) await _images.deleteUrl(url);
    }
    if (!mounted) return;
    setState(() {});
    showMessage(context, 'تم حفظ بيانات المتجر');
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return PageWidth(
      max: 560,
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppButton(
              label: widget.store.reviewsCount == 0
                  ? 'تقييمات العملاء'
                  : 'تقييمات العملاء • ${widget.store.rating.toStringAsFixed(1)} (${widget.store.reviewsCount})',
              icon: Icons.star_rounded,
              kind: ButtonKind.outline,
              onPressed: () => ReviewsScreen.open(context, widget.store),
            ),
            const SizedBox(height: 20),
            const Text('صورة الغلاف', style: AppTypography.titleMedium),
            const SizedBox(height: 8),
            PhotoField(
              label: 'الغلاف',
              url: _coverUrl,
              file: _cover,
              onPicked: (f) => setState(() => _cover = f),
              onRemoved: () => setState(() {
                _cover = null;
                _coverUrl = '';
              }),
            ),
            const Text('الشعار', style: AppTypography.titleMedium),
            const SizedBox(height: 8),
            PhotoField(
              label: 'الشعار',
              height: 110,
              url: _logoUrl,
              file: _logo,
              onPicked: (f) => setState(() => _logo = f),
              onRemoved: () => setState(() {
                _logo = null;
                _logoUrl = '';
              }),
            ),
            gap,
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'اسم المتجر'),
              validator: Validators.text('الاسم', min: 2, max: 60),
            ),
            gap,
            TextFormField(
              controller: _description,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'وصف قصير'),
              validator: Validators.text('الوصف', min: 0, max: 500),
            ),
            gap,
            TextFormField(
              controller: _phone,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'رقم موبايل المتجر'),
              validator: Validators.phone,
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _minimum,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'أقل طلب (ج.م)'),
                    validator: Validators.amount('أقل طلب'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'وقت التجهيز (دقيقة)'),
                    validator: Validators.amount('الوقت', min: 1, max: 600),
                  ),
                ),
              ],
            ),
            gap,
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'عنوان المتجر'),
              validator: Validators.text('العنوان', min: 2, max: 200),
            ),
            gap,
            LocationField(point: _point, onChanged: (p) => setState(() => _point = p)),
            gap,
            HoursField(hours: _hours, onChanged: (h) => setState(() => _hours = h)),
            gap,
            AppButton(label: 'حفظ', onPressed: _save),
          ],
        ),
      ),
    );
  }
}
