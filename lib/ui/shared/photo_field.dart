import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/di.dart';
import '../../core/theme/app_colors.dart';
import '../../data/image_repository.dart';
import '../widgets/common.dart';
import '../widgets/feedback.dart';

/// Chooses a photo and previews it. Uploading happens when the form is saved.
class PhotoField extends StatelessWidget {
  const PhotoField({
    super.key,
    required this.url,
    required this.file,
    required this.onPicked,
    required this.onRemoved,
    this.label = 'صورة',
    this.height = 160,
  });

  final String url;
  final XFile? file;
  final ValueChanged<XFile> onPicked;
  final VoidCallback onRemoved;
  final String label;
  final double height;

  Future<void> _pick(BuildContext context, {bool camera = false}) => tryAction(context, () async {
    final picked = await sl<ImageRepository>().pick(camera: camera);
    if (picked != null) onPicked(picked);
  });

  @override
  Widget build(BuildContext context) {
    final hasPhoto = file != null || url.isNotEmpty;
    return Column(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _pick(context),
          child: file == null
              ? AppImage(
                  url,
                  width: double.infinity,
                  height: height,
                  fallback: Icons.add_photo_alternate_rounded,
                )
              : ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _Preview(file!, height: height),
                ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              onPressed: () => _pick(context),
              icon: const Icon(Icons.photo_library_rounded, size: 18),
              label: Text(hasPhoto ? 'تغيير $label' : 'إضافة $label'),
            ),
            if (!kIsWeb)
              TextButton.icon(
                onPressed: () => _pick(context, camera: true),
                icon: const Icon(Icons.photo_camera_rounded, size: 18),
                label: const Text('الكاميرا'),
              ),
            if (hasPhoto)
              TextButton(
                onPressed: onRemoved,
                child: const Text('إزالة', style: TextStyle(color: AppColors.error)),
              ),
          ],
        ),
      ],
    );
  }
}

class _Preview extends StatefulWidget {
  const _Preview(this.file, {required this.height});

  final XFile file;
  final double height;

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  late Future<Uint8List> _bytes = widget.file.readAsBytes();

  @override
  void didUpdateWidget(_Preview old) {
    super.didUpdateWidget(old);
    if (old.file.path != widget.file.path) _bytes = widget.file.readAsBytes();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: widget.height,
    width: double.infinity,
    child: FutureBuilder(
      future: _bytes,
      builder: (_, s) => s.hasData ? Image.memory(s.data!, fit: BoxFit.cover) : const LoadingView(),
    ),
  );
}
