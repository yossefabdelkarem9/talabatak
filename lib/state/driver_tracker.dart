import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../core/logger.dart';
import '../data/live_location.dart';

enum TrackerState { off, starting, sharing, noPermission, gpsOff, weak }

/// Shares the driver's position while a trip is on the way to the customer,
/// and only then.
///
/// Battery and data: the phone reports a move of at least 20 m, and at most
/// one update is sent every 5 seconds.
class DriverTracker extends ChangeNotifier {
  DriverTracker(this._live);

  static const _interval = Duration(seconds: 5);

  /// A little under [_interval]: a fix that comes a moment early still counts.
  static const _minGap = Duration(seconds: 4);
  static const _minMetres = 20;

  /// Without GPS a device guesses, often a whole city away: worse than nothing
  /// for the customer who is waiting.
  static const _worstAccuracy = 500.0;

  final LiveLocation _live;
  StreamSubscription<Position>? _sub;
  String? _orderId;
  DateTime _lastSent = DateTime.fromMillisecondsSinceEpoch(0);

  TrackerState state = TrackerState.off;

  /// Shown on the driver's own map. Never stored.
  Position? position;

  void _set(TrackerState s) {
    state = s;
    notifyListeners();
  }

  /// Starts sharing for [orderId], or stops when it is null.
  Future<void> follow(String? orderId) async {
    if (orderId == _orderId) return;
    _orderId = orderId;
    await _sub?.cancel();
    _sub = null;
    _lastSent = DateTime.fromMillisecondsSinceEpoch(0);
    if (orderId == null) {
      position = null;
      return _set(TrackerState.off);
    }
    await start();
  }

  /// Also called by the "allow location" button.
  Future<void> start() async {
    final orderId = _orderId;
    if (orderId == null) return;
    _set(TrackerState.starting);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return _set(TrackerState.gpsOff);
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return _set(TrackerState.noPermission);
      }
    } catch (e, s) {
      Log.error('Location permission failed', e, s);
      return _set(TrackerState.noPermission);
    }
    if (_orderId != orderId) return;
    await _sub?.cancel();
    _sub = Geolocator.getPositionStream(
      locationSettings: _settings(),
    ).listen(_onPosition, onError: (Object _) => _set(TrackerState.gpsOff));
  }

  void _onPosition(Position p) {
    if (p.accuracy > _worstAccuracy) return _set(TrackerState.weak);
    position = p;
    _set(TrackerState.sharing);
    final now = DateTime.now();
    final orderId = _orderId;
    if (orderId == null || now.difference(_lastSent) < _minGap) return;
    _lastSent = now;
    _live
        .publish(orderId, latitude: p.latitude, longitude: p.longitude)
        .catchError((Object e) => Log.info('Position not sent: $e'));
  }

  static LocationSettings _settings() {
    if (kIsWeb) return const LocationSettings(distanceFilter: _minMetres);
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AndroidSettings(
        distanceFilter: _minMetres,
        intervalDuration: _interval,
        // Keeps sharing while the driver uses the maps app.
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'توصيل جارٍ',
          notificationText: 'موقعك ظاهر للعميل حتى تسليم الطلب',
          enableWakeLock: true,
        ),
      ),
      TargetPlatform.iOS => AppleSettings(
        distanceFilter: _minMetres,
        activityType: ActivityType.automotiveNavigation,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: true,
      ),
      _ => const LocationSettings(distanceFilter: _minMetres),
    };
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
