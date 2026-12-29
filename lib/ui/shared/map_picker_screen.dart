import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../models/app_config.dart';
import '../../state/live_config.dart';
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

  /// Position known within this many metres. A computer without GPS guesses from
  /// the internet line, often a whole city away.
  static const _goodAccuracy = 500.0;

  /// The device's position, when it is good enough to show.
  ({LatLng at, double accuracy})? _me;
  late LatLng _pin = widget.initial ?? _centre;

  AppConfig get _config => context.read<LiveConfig>().value;
  LatLng get _centre => LatLng(_config.serviceLatitude, _config.serviceLongitude);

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
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.best,
              timeLimit: Duration(seconds: 15),
            ),
          );
          if (!mounted) return;
          final here = LatLng(p.latitude, p.longitude);
          if (p.accuracy > _goodAccuracy) {
            quiet = false;
            problem =
                'جهازك لا يعرف مكانك بدقة (الخطأ نحو ${distance(p.accuracy)}). '
                'حرّك الخريطة بيدك إلى مكانك، أو افتح التطبيق من موبايل به GPS';
          } else {
            setState(() => _me = (at: here, accuracy: p.accuracy));
            if (_config.serves(p.latitude, p.longitude) || !quiet) _map.move(here, 17);
          }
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
          // For a screen reader the map is one large button that hides the others.
          ExcludeSemantics(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _pin,
                initialZoom: widget.initial == null ? 15 : 17,
                onPositionChanged: (camera, _) => setState(() => _pin = camera.center),
                onMapReady: () {
                  if (widget.initial == null) _goToMe(quiet: true);
                },
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                ...mapLayers(),
                if (_me case (:final at, :final accuracy))
                  CircleLayer(
                    circles: [
                      CircleMarker(
                        point: at,
                        radius: accuracy,
                        useRadiusInMeter: true,
                        color: AppColors.electricBlue.withValues(alpha: 0.15),
                      ),
                      CircleMarker(
                        point: at,
                        radius: 7,
                        color: AppColors.electricBlue,
                        borderColor: Colors.white,
                        borderStrokeWidth: 2,
                      ),
                    ],
                  ),
                mapCredit(),
              ],
            ),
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
              if (_config.serves(_pin.latitude, _pin.longitude))
                Text('حرّك الخريطة حتى يقف الدبوس على المكان بالضبط', style: AppTypography.bodySmall)
              else
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'هذا المكان خارج نطاق التوصيل '
                        '(على بعد ${distance(_config.metresFromCentre(_pin.latitude, _pin.longitude))} من المركز)',
                        style: AppTypography.bodySmall.copyWith(color: AppColors.warning),
                      ),
                    ),
                    TextButton(onPressed: () => _map.move(_centre, 15), child: const Text('ارجع لمنطقتنا')),
                  ],
                ),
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
