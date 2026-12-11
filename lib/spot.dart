import 'dart:typed_data';

enum Price {
  cheap('Murah', 'Di bawah Rp20.000', '< Rp20 rb'),
  medium('Sedang', 'Rp20.000–Rp40.000', 'Rp20–40 rb');

  const Price(this.label, this.description, this.shortLabel);

  final String label;
  final String description;
  final String shortLabel;
}

enum SpotType {
  cafeWfc('cafe_wfc', 'Kafe WFC', 'Kafe yang nyaman untuk kerja/nugas'),
  wfaSpace('wfa_space', 'Khusus WFA', 'Coworking atau ruang kerja khusus'),
  library('library', 'Perpustakaan', 'Perpustakaan atau ruang baca');

  const SpotType(this.apiValue, this.label, this.description);

  final String apiValue;
  final String label;
  final String description;

  static SpotType fromApi(String? raw) {
    for (final value in SpotType.values) {
      if (value.apiValue == raw) return value;
    }
    return SpotType.cafeWfc;
  }
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.username,
    required this.name,
    this.studyProgram = '',
    this.createdAt,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final createdAtRaw = json['created_at'] as String?;
    return AuthUser(
      id: json['id'].toString(),
      username: (json['username'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      studyProgram: (json['study_program'] as String? ?? '').trim(),
      createdAt: createdAtRaw != null ? DateTime.tryParse(createdAtRaw) : null,
    );
  }

  final String id;
  final String username;
  final String name;
  final String studyProgram;
  final DateTime? createdAt;

  String get initials {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.first.isEmpty) return '';
    return words
        .take(2)
        .map((word) => String.fromCharCode(word.runes.first))
        .join()
        .toUpperCase();
  }

  AuthUser copyWith({String? name, String? studyProgram}) {
    return AuthUser(
      id: id,
      username: username,
      name: name ?? this.name,
      studyProgram: studyProgram ?? this.studyProgram,
      createdAt: createdAt,
    );
  }
}

class AuthSession {
  const AuthSession({required this.token, required this.user});

  final String token;
  final AuthUser user;
}

class VisitUpdateResult {
  const VisitUpdateResult({
    required this.spotId,
    required this.isVisited,
    this.visitedAt,
  });

  final String spotId;
  final bool isVisited;
  final DateTime? visitedAt;
}

class RatingSummary {
  const RatingSummary({
    this.count = 0,
    this.overall,
    this.wifi,
    this.power,
    this.comfort,
    this.price,
  });

  factory RatingSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const RatingSummary();
    return RatingSummary(
      count: (json['count'] as num?)?.toInt() ?? 0,
      overall: (json['overall'] as num?)?.toDouble(),
      wifi: (json['wifi'] as num?)?.toDouble(),
      power: (json['power'] as num?)?.toDouble(),
      comfort: (json['comfort'] as num?)?.toDouble(),
      price: (json['price'] as num?)?.toDouble(),
    );
  }

  final int count;
  final double? overall;
  final double? wifi;
  final double? power;
  final double? comfort;
  final double? price;

  bool get hasRatings => count > 0 && overall != null;

  static String formatScore(double score) {
    return score.toStringAsFixed(1).replaceAll('.', ',');
  }
}

class AspectRating {
  const AspectRating({
    required this.wifi,
    required this.power,
    required this.comfort,
    required this.price,
  });

  static AspectRating? tryFromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final wifi = (json['wifi'] as num?)?.toInt();
    final power = (json['power'] as num?)?.toInt();
    final comfort = (json['comfort'] as num?)?.toInt();
    final price = (json['price'] as num?)?.toInt();
    if (wifi == null || power == null || comfort == null || price == null) {
      return null;
    }
    return AspectRating(
      wifi: wifi,
      power: power,
      comfort: comfort,
      price: price,
    );
  }

  final int wifi;
  final int power;
  final int comfort;
  final int price;
}

class RatingUpdateResult {
  const RatingUpdateResult({
    required this.spotId,
    required this.summary,
    required this.myRating,
  });

  final String spotId;
  final RatingSummary summary;
  final AspectRating myRating;
}

class Spot {
  const Spot({
    required this.id,
    required this.name,
    required this.address,
    required this.price,
    required this.contributor,
    this.spotType = SpotType.cafeWfc,
    this.lat,
    this.lng,
    this.hours = '',
    this.facilities = const [],
    this.note = '',
    this.coverBytes,
    this.photoUrl,
    this.ownerUserId,
    this.deviceId,
    this.createdAt,
    this.isOwn = false,
    this.isVisited = false,
    this.visitedAt,
    this.ratingSummary = const RatingSummary(),
    this.myRating,
  });

  factory Spot.fromJson(Map<String, dynamic> json, {String? currentUserId}) {
    final priceRaw = json['price_category'] as String? ?? 'cheap';
    final price = priceRaw == 'medium' ? Price.medium : Price.cheap;
    final spotType = SpotType.fromApi(json['spot_type'] as String?);
    final rawFacilities = json['facilities'];
    final facilities = rawFacilities is List
        ? rawFacilities
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    final ownerUserId = json['owner_user_id']?.toString();
    final deviceId = json['device_id'] as String?;
    final createdAtRaw = json['created_at'] as String?;
    final visitedAtRaw = json['visited_at'] as String?;
    final rawSummary = json['rating_summary'];
    final rawMyRating = json['my_rating'];

    return Spot(
      id: json['id'].toString(),
      name: (json['name'] as String? ?? '').trim(),
      address: (json['address'] as String? ?? '').trim(),
      price: price,
      spotType: spotType,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      hours: (json['open_hours'] as String? ?? '').trim(),
      facilities: facilities,
      note: (json['note'] as String? ?? '').trim(),
      contributor: (json['contributor_name'] as String? ?? '').trim(),
      photoUrl: json['photo_url'] as String?,
      ownerUserId: ownerUserId,
      deviceId: deviceId,
      createdAt: createdAtRaw != null ? DateTime.tryParse(createdAtRaw) : null,
      isOwn:
          currentUserId != null &&
          currentUserId.isNotEmpty &&
          ownerUserId == currentUserId,
      isVisited: json['is_visited'] == true,
      visitedAt: visitedAtRaw != null ? DateTime.tryParse(visitedAtRaw) : null,
      ratingSummary: RatingSummary.fromJson(
        rawSummary is Map<String, dynamic> ? rawSummary : null,
      ),
      myRating: AspectRating.tryFromJson(
        rawMyRating is Map<String, dynamic> ? rawMyRating : null,
      ),
    );
  }

  final String id;
  final String name;
  final String address;
  final Price price;
  final SpotType spotType;
  final double? lat;
  final double? lng;
  final String hours;
  final List<String> facilities;
  final String note;
  final String contributor;
  final Uint8List? coverBytes;
  final String? photoUrl;
  final String? ownerUserId;
  final String? deviceId;
  final DateTime? createdAt;
  final bool isOwn;
  final bool isVisited;
  final DateTime? visitedAt;
  final RatingSummary ratingSummary;
  final AspectRating? myRating;

  bool get hasCoordinates => lat != null && lng != null;

  Spot copyWith({
    RatingSummary? ratingSummary,
    AspectRating? myRating,
    bool? isVisited,
    DateTime? visitedAt,
    bool clearVisitedAt = false,
  }) {
    return Spot(
      id: id,
      name: name,
      address: address,
      price: price,
      spotType: spotType,
      contributor: contributor,
      lat: lat,
      lng: lng,
      hours: hours,
      facilities: facilities,
      note: note,
      coverBytes: coverBytes,
      photoUrl: photoUrl,
      ownerUserId: ownerUserId,
      deviceId: deviceId,
      createdAt: createdAt,
      isOwn: isOwn,
      isVisited: isVisited ?? this.isVisited,
      visitedAt: clearVisitedAt ? null : (visitedAt ?? this.visitedAt),
      ratingSummary: ratingSummary ?? this.ratingSummary,
      myRating: myRating ?? this.myRating,
    );
  }
}

String formatIndonesianDate(DateTime dateTime) {
  final local = dateTime.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}
