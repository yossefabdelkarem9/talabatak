import 'parse.dart';

class Address {
  const Address({
    this.id = '',
    this.label = '',
    this.line = '',
    this.city = '',
    this.area = '',
    this.building = '',
    this.floor = '',
    this.apartment = '',
    this.landmark = '',
    this.instructions = '',
    required this.latitude,
    required this.longitude,
    this.isDefault = false,
  });

  factory Address.fromMap(String id, Json d) => Address(
        id: id,
        label: d.str('label'),
        line: d.str('addressLine1'),
        city: d.str('city'),
        area: d.str('area'),
        building: d.str('buildingNumber'),
        floor: d.str('floor'),
        apartment: d.str('apartment'),
        landmark: d.str('landmark'),
        instructions: d.str('instructions'),
        latitude: d.number('latitude'),
        longitude: d.number('longitude'),
        isDefault: d.flag('isDefault'),
      );

  final String id;
  final String label;
  final String line;
  final String city;
  final String area;
  final String building;
  final String floor;
  final String apartment;
  final String landmark;
  final String instructions;
  final double latitude;
  final double longitude;
  final bool isDefault;

  Json toMap() => {
        'label': label,
        'addressLine1': line,
        'city': city,
        'area': area,
        'buildingNumber': building,
        'floor': floor,
        'apartment': apartment,
        'landmark': landmark,
        'instructions': instructions,
        'latitude': latitude,
        'longitude': longitude,
      };

  String get full => [
        line,
        if (building.isNotEmpty) 'عمارة $building',
        if (floor.isNotEmpty) 'الدور $floor',
        if (apartment.isNotEmpty) 'شقة $apartment',
        area,
        city,
      ].where((s) => s.isNotEmpty).join('، ');
}
