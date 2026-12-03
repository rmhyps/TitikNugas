import 'package:flutter_test/flutter_test.dart';
import 'package:titik_nugas/services/location_service.dart';
import 'package:titik_nugas/spot.dart';

void main() {
  group('Spot.fromJson', () {
    test('memetakan respons API dan menandai isOwn dari device_id', () {
      final json = <String, dynamic>{
        'id': 'spot-1',
        'name': 'Kopi Sela',
        'address': 'Jl. Kampus',
        'lat': -7.9522,
        'lng': 112.6137,
        'price_category': 'medium',
        'open_hours': '08.00-22.00',
        'facilities': ['Wi-Fi', 'Colokan'],
        'photo_url': 'https://apitn.qrisync.net/uploads/spot-1.jpg',
        'note': 'Nyaman buat nugas.',
        'contributor_name': 'Hanif',
        'device_id': 'tn-123',
        'created_at': '2026-12-03T10:00:00Z',
      };

      final own = Spot.fromJson(json, currentDeviceId: 'tn-123');
      expect(own.id, 'spot-1');
      expect(own.price, Price.medium);
      expect(own.isOwn, isTrue);
      expect(own.hasCoordinates, isTrue);
      expect(own.photoUrl, 'https://apitn.qrisync.net/uploads/spot-1.jpg');

      final other = Spot.fromJson(json, currentDeviceId: 'tn-other');
      expect(other.isOwn, isFalse);
    });
  });

  group('LocationService.formatDistance', () {
    const service = LocationService();

    test('memformat meter dan kilometer dengan benar', () {
      expect(service.formatDistance(350), '350 m');
      expect(service.formatDistance(1450), '1,5 km');
    });
  });
}
