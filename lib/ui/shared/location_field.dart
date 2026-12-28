import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../widgets/common.dart';
import '../widgets/maps.dart';
import 'map_picker_screen.dart';

/// Shows the chosen point on a small map; tapping opens the picker.
class LocationField extends StatelessWidget {
  const LocationField({super.key, required this.point, required this.onChanged});

  final LatLng? point;
  final ValueChanged<LatLng> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (point != null) ...[
          IgnorePointer(
            child: RouteMap(
              key: ValueKey(point),
              height: 150,
              points: [MapPoint(point!, Icons.location_on_rounded)],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Panel(
          onTap: () async {
            final picked = await pickLocation(context, initial: point);
            if (picked != null) onChanged(picked);
          },
          child: Row(
            children: [
              const Icon(Icons.map_rounded, color: AppColors.orangeAccent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  point == null ? 'حدّد الموقع على الخريطة' : 'تغيير الموقع على الخريطة',
                  style: AppTypography.titleMedium,
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textTertiary),
            ],
          ),
        ),
      ],
    );
  }
}
