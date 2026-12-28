import 'package:firebase_database/firebase_database.dart';

import '../models/parse.dart';

class DriverPosition {
  const DriverPosition({required this.latitude, required this.longitude, required this.at});

  final double latitude;
  final double longitude;
  final DateTime at;
}

/// The driver's live position. There is exactly one value per running trip and
/// every update overwrites it; the server deletes it at delivery. Nothing is
/// ever accumulated.
class LiveLocation {
  LiveLocation(this._db);

  final FirebaseDatabase _db;

  Stream<DriverPosition?> watch(String orderId) =>
      _db.ref('tracks/$orderId/pos').onValue.map((event) {
        final d = asJson(event.snapshot.value);
        if (d['lat'] is! num || d['lng'] is! num) return null;
        return DriverPosition(
          latitude: d.number('lat'),
          longitude: d.number('lng'),
          at: DateTime.fromMillisecondsSinceEpoch(d.integer('t')),
        );
      });

  Future<void> publish(String orderId, {required double latitude, required double longitude}) =>
      _db.ref('tracks/$orderId/pos').set({
        'lat': latitude,
        'lng': longitude,
        't': ServerValue.timestamp,
      });
}
