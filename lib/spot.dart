import 'dart:typed_data';

enum Price {
  cheap('Murah', 'Di bawah Rp20.000', '< Rp20 rb'),
  medium('Sedang', 'Rp20.000–Rp40.000', 'Rp20–40 rb');

  const Price(this.label, this.description, this.shortLabel);

  final String label;
  final String description;
  final String shortLabel;
}

class Spot {
  const Spot({
    required this.id,
    required this.name,
    required this.address,
    required this.price,
    required this.contributor,
    this.lat,
    this.lng,
    this.hours = '',
    this.facilities = const [],
    this.note = '',
    this.coverAsset,
    this.coverBytes,
    this.photoUrl,
    this.deviceId,
    this.createdAt,
    this.isOwn = false,
  });

  factory Spot.fromJson(Map<String, dynamic> json, {String? currentDeviceId}) {
    final priceRaw = json['price_category'] as String? ?? 'cheap';
    final price = priceRaw == 'medium' ? Price.medium : Price.cheap;
    final rawFacilities = json['facilities'];
    final facilities = rawFacilities is List
        ? rawFacilities
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList(growable: false)
        : const <String>[];
    final deviceId = json['device_id'] as String?;
    final createdAtRaw = json['created_at'] as String?;

    return Spot(
      id: json['id'].toString(),
      name: (json['name'] as String? ?? '').trim(),
      address: (json['address'] as String? ?? '').trim(),
      price: price,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      hours: (json['open_hours'] as String? ?? '').trim(),
      facilities: facilities,
      note: (json['note'] as String? ?? '').trim(),
      contributor: (json['contributor_name'] as String? ?? '').trim(),
      photoUrl: json['photo_url'] as String?,
      deviceId: deviceId,
      createdAt: createdAtRaw != null ? DateTime.tryParse(createdAtRaw) : null,
      isOwn:
          currentDeviceId != null &&
          currentDeviceId.isNotEmpty &&
          deviceId == currentDeviceId,
    );
  }

  final String id;
  final String name;
  final String address;
  final Price price;
  final double? lat;
  final double? lng;
  final String hours;
  final List<String> facilities;
  final String note;
  final String contributor;
  final String? coverAsset;
  final Uint8List? coverBytes;
  final String? photoUrl;
  final String? deviceId;
  final DateTime? createdAt;
  final bool isOwn;

  bool get hasCoordinates => lat != null && lng != null;
}

class ContributorProfile {
  const ContributorProfile({this.name = '', this.studyProgram = ''});

  final String name;
  final String studyProgram;

  String get initials {
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.first.isEmpty) return '';
    return words
        .take(2)
        .map((word) => String.fromCharCode(word.runes.first))
        .join()
        .toUpperCase();
  }
}
