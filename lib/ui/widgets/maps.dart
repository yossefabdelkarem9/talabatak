import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/env.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/validators.dart';
import 'feedback.dart';

const cairo = LatLng(30.0444, 31.2357);

/// The map picture itself plus the credit its licence requires.
List<Widget> mapLayers() => [
      TileLayer(urlTemplate: AppEnv.mapTileUrl, userAgentPackageName: 'app.talabatak', maxZoom: 19),
    ];

Widget mapCredit() => const Align(
      alignment: Alignment.bottomLeft,
      child: ColoredBox(
        color: Color(0xB3FFFFFF),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 10, color: Colors.black87)),
        ),
      ),
    );

class MapPoint {
  const MapPoint(this.position, this.icon, {this.color = AppColors.electricBlue, this.label = ''});

  final LatLng position;
  final IconData icon;
  final Color color;
  final String label;
}

/// A map showing a few points and the line between them, always framed so
/// that every point is visible.
class RouteMap extends StatefulWidget {
  const RouteMap({super.key, required this.points, this.route = const [], this.height = 240});

  final List<MapPoint> points;
  final List<LatLng> route;
  final double height;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final _controller = MapController();
  bool _ready = false;
  bool _touched = false;

  @override
  void didUpdateWidget(RouteMap old) {
    super.didUpdateWidget(old);
    // Follow the driver until the person moves the map themselves.
    if (_ready && !_touched) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.fitCamera(_fit());
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  CameraFit _fit() => CameraFit.coordinates(
        coordinates: [for (final p in widget.points) p.position],
        padding: const EdgeInsets.all(48),
        maxZoom: 16,
      );

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: widget.height,
        child: FlutterMap(
          mapController: _controller,
          options: MapOptions(
            initialCameraFit: _fit(),
            onMapReady: () => _ready = true,
            onPositionChanged: (_, byHand) {
              if (byHand) _touched = true;
            },
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          ),
          children: [
            ...mapLayers(),
            if (widget.route.length > 1)
              PolylineLayer(
                polylines: [
                  Polyline(points: widget.route, strokeWidth: 4, color: AppColors.electricBlue),
                ],
              ),
            MarkerLayer(
              markers: [
                for (final p in widget.points)
                  Marker(
                    point: p.position,
                    width: 40,
                    height: 40,
                    child: Tooltip(
                      message: p.label,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Icon(p.icon, color: Colors.white, size: 22),
                      ),
                    ),
                  ),
              ],
            ),
            mapCredit(),
          ],
        ),
      ),
    );
  }
}

double metresBetween(LatLng a, LatLng b) => const Distance().as(LengthUnit.Meter, a, b);

/// Orders [stops] for a short trip: from [start], always the nearest next.
List<T> nearestFirst<T>(LatLng start, List<T> stops, LatLng Function(T) at) {
  final left = [...stops];
  final result = <T>[];
  var here = start;
  while (left.isNotEmpty) {
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < left.length; i++) {
      final d = metresBetween(here, at(left[i]));
      if (d < bestDistance) (best, bestDistance) = (i, d);
    }
    here = at(left[best]);
    result.add(left.removeAt(best));
  }
  return result;
}

/// Length of the drive through all [points], as the crow flies.
double tripMetres(List<LatLng> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += metresBetween(points[i - 1], points[i]);
  }
  return math.max(total, 0);
}

String _coords(LatLng p) => '${p.latitude},${p.longitude}';

/// Turn-by-turn navigation in the phone's maps app, through every stop.
Future<void> openNavigation(BuildContext context, List<LatLng> stops) => _launch(
      context,
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'travelmode': 'driving',
        'destination': _coords(stops.last),
        if (stops.length > 1) 'waypoints': stops.take(stops.length - 1).map(_coords).join('|'),
      }),
    );

Future<void> call(BuildContext context, String phone) => _launch(context, Uri(scheme: 'tel', path: phone));

Future<void> whatsApp(BuildContext context, String phone) =>
    _launch(context, Uri.https('wa.me', '/${(normalizePhone(phone) ?? phone).replaceAll('+', '')}'));

Future<void> _launch(BuildContext context, Uri uri) async {
  var opened = false;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // Reported below.
  }
  if (!opened && context.mounted) showMessage(context, 'تعذّر فتح التطبيق المطلوب', isError: true);
}

/// Call and WhatsApp buttons next to a person's name.
class ContactRow extends StatelessWidget {
  const ContactRow({super.key, required this.icon, required this.name, required this.phone, this.subtitle});

  final IconData icon;
  final String name;
  final String phone;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppTypography.titleMedium),
              Text(subtitle ?? localPhone(phone), style: AppTypography.bodySmall),
            ],
          ),
        ),
        if (phone.isNotEmpty) ...[
          IconButton(
            tooltip: 'اتصال',
            onPressed: () => call(context, phone),
            icon: const Icon(Icons.call_rounded, color: AppColors.success),
          ),
          IconButton(
            tooltip: 'واتساب',
            onPressed: () => whatsApp(context, phone),
            icon: const Icon(Icons.chat_rounded, color: AppColors.success),
          ),
        ],
      ],
    );
  }
}
