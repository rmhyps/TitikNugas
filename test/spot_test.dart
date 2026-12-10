import 'package:flutter_test/flutter_test.dart';
import 'package:titik_nugas/services/location_service.dart';
import 'package:titik_nugas/spot.dart';

void main() {
  group('Spot.fromJson', () {
    test('memetakan respons API, isOwn, rating_summary, dan my_rating', () {
      final json = <String, dynamic>{
        'id': 'spot-1',
        'name': 'Kopi Sela',
        'address': 'Jl. Kampus',
        'lat': -7.9522,
        'lng': 112.6137,
        'price_category': 'medium',
        'spot_type': 'wfa_space',
        'open_hours': '08.00-22.00',
        'facilities': ['Wi-Fi', 'Colokan'],
        'photo_url': 'https://apitn.qrisync.net/uploads/spot-1.jpg',
        'note': 'Nyaman buat nugas.',
        'contributor_name': 'Hanif',
        'device_id': 'tn-123',
        'created_at': '2026-12-03T10:00:00Z',
        'rating_summary': {
          'count': 2,
          'overall': 4.5,
          'wifi': 4.5,
          'power': 4.0,
          'comfort': 5.0,
          'price': 4.5,
        },
        'my_rating': {'wifi': 5, 'power': 4, 'comfort': 5, 'price': 4},
      };

      final own = Spot.fromJson(json, currentDeviceId: 'tn-123');
      expect(own.id, 'spot-1');
      expect(own.price, Price.medium);
      expect(own.spotType, SpotType.wfaSpace);
      expect(own.isOwn, isTrue);
      expect(own.hasCoordinates, isTrue);
      expect(own.photoUrl, 'https://apitn.qrisync.net/uploads/spot-1.jpg');
      expect(own.ratingSummary.hasRatings, isTrue);
      expect(own.ratingSummary.count, 2);
      expect(own.ratingSummary.overall, 4.5);
      expect(own.myRating?.wifi, 5);
      expect(own.myRating?.power, 4);

      final other = Spot.fromJson(json, currentDeviceId: 'tn-other');
      expect(other.isOwn, isFalse);
    });

    test('menangani rating_summary kosong dan my_rating null', () {
      final json = <String, dynamic>{
        'id': 'spot-2',
        'name': 'Ruang Baca',
        'address': 'Perpustakaan',
        'price_category': 'cheap',
        'rating_summary': {
          'count': 0,
          'overall': null,
          'wifi': null,
          'power': null,
          'comfort': null,
          'price': null,
        },
        'my_rating': null,
      };

      final spot = Spot.fromJson(json);
      expect(spot.spotType, SpotType.cafeWfc);
      expect(spot.ratingSummary.hasRatings, isFalse);
      expect(spot.ratingSummary.count, 0);
      expect(spot.myRating, isNull);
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
