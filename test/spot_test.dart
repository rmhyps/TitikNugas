import 'package:flutter_test/flutter_test.dart';
import 'package:titik_nugas/services/location_service.dart';
import 'package:titik_nugas/spot.dart';

void main() {
  group('AuthUser.fromJson', () {
    test('memetakan akun dan inisial nama dengan benar', () {
      final user = AuthUser.fromJson({
        'id': 'user-1',
        'username': 'hanif',
        'name': 'Hanif Putra',
        'study_program': 'S1 Informatika',
        'created_at': '2026-12-11T10:00:00Z',
      });

      expect(user.id, 'user-1');
      expect(user.username, 'hanif');
      expect(user.initials, 'HP');
      expect(user.studyProgram, 'S1 Informatika');
    });
  });

  group('Spot.fromJson', () {
    test(
      'memetakan respons API, isOwn, isVisited, rating_summary, dan my_rating',
      () {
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
          'owner_user_id': 'user-1',
          'is_visited': true,
          'visited_at': '2026-12-11T12:00:00Z',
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

        final own = Spot.fromJson(json, currentUserId: 'user-1');
        expect(own.id, 'spot-1');
        expect(own.price, Price.medium);
        expect(own.spotType, SpotType.wfaSpace);
        expect(own.isOwn, isTrue);
        expect(own.isVisited, isTrue);
        expect(own.visitedAt, isNotNull);
        expect(own.hasCoordinates, isTrue);
        expect(own.photoUrl, 'https://apitn.qrisync.net/uploads/spot-1.jpg');
        expect(own.ratingSummary.hasRatings, isTrue);
        expect(own.ratingSummary.count, 2);
        expect(own.ratingSummary.overall, 4.5);
        expect(own.myRating?.wifi, 5);
        expect(own.myRating?.power, 4);

        final other = Spot.fromJson(json, currentUserId: 'user-other');
        expect(other.isOwn, isFalse);
      },
    );

    test(
      'menangani rating_summary kosong, is_visited false, dan my_rating null',
      () {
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
        expect(spot.isVisited, isFalse);
        expect(spot.visitedAt, isNull);
        expect(spot.ratingSummary.hasRatings, isFalse);
        expect(spot.ratingSummary.count, 0);
        expect(spot.myRating, isNull);
      },
    );
  });

  group('LocationService.formatDistance', () {
    const service = LocationService();

    test('memformat meter dan kilometer dengan benar', () {
      expect(service.formatDistance(350), '350 m');
      expect(service.formatDistance(1450), '1,5 km');
    });
  });
}
