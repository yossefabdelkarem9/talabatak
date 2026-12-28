import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/maps.dart';

/// Move the map under the pin, then confirm. Returns the chosen point.
Future<LatLng?> pickLocation(BuildContext context, {LatLng? initial}) =>
    Navigator.of(context).push<LatLng>(MaterialPageRoute(builder: (_) => MapPickerScreen(initial: initial)));

class MapPickerScreen extends StatefulWidget {
  const MapPickerScreen({super.key, this.initial});

  final LatLng? initial;

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final _map = MapController();
  bool _locating = false;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _goToMe({bool quiet = false}) async {
    setState(() => _locating = true);
    String? problem;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        problem = 'شغّل خدمة الموقع (GPS) في الموبايل';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          problem = 'اسمح للتطبيق باستخدام الموقع من إعدادات الموبايل، أو حرّك الخريطة بيدك';
        } else {
          final p = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(timeLimit: Duration(seconds: 12)),
          );
          if (mounted) _map.move(LatLng(p.latitude, p.longitude), 17);
        }
      }
    } catch (_) {
      problem = 'تعذّر تحديد موقعك. حرّك الخريطة بيدك';
    }
    if (!mounted) return;
    setState(() => _locating = false);
    if (problem != null && !quiet) showMessage(context, problem, isError: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حدّد الموقع على الخريطة')),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: widget.initial ?? cairo,
              initialZoom: widget.initial == null ? 13 : 17,
              onMapReady: () {
                if (widget.initial == null) _goToMe(quiet: true);
              },
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [...mapLayers(), mapCredit()],
          ),
          // The tip of the pin sits exactly on the map's centre.
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 44),
                child: Icon(Icons.location_on, size: 48, color: AppColors.error),
              ),
            ),
          ),
          PositionedDirectional(
            end: 16,
            bottom: 32,
            child: FloatingActionButton(
              heroTag: null,
              tooltip: 'موقعي الحالي',
              onPressed: _locating ? null : _goToMe,
              child: _locating
                  ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('حرّك الخريطة حتى يقف الدبوس على المكان بالضبط', style: AppTypography.bodySmall),
              const SizedBox(height: 8),
              AppButton(
                label: 'تأكيد الموقع',
                icon: Icons.check_rounded,
                onPressed: () async => Navigator.pop(context, _map.camera.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
