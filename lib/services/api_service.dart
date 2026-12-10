import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../spot.dart';

class ApiException implements Exception {
  const ApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Klien REST API untuk backend FastAPI + MySQL Titik Nugas.
class ApiService {
  ApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      baseUrl = (baseUrl ?? _defaultBaseUrl).replaceAll(RegExp(r'/+$'), '');

  static const _defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://apitn.qrisync.net',
  );
  static const _timeout = Duration(seconds: 20);

  final http.Client _client;
  final String baseUrl;

  Future<List<Spot>> fetchSpots({required String currentDeviceId}) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots');
    final headers = <String, String>{
      if (currentDeviceId.isNotEmpty) 'X-Device-Id': currentDeviceId,
    };
    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(_extractError(response.body, response.statusCode));
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> || body['items'] is! List) {
        throw const ApiException('Format respons server tidak sesuai.');
      }
      final items = body['items'] as List;
      return items
          .whereType<Map<String, dynamic>>()
          .map((item) => Spot.fromJson(item, currentDeviceId: currentDeviceId))
          .toList(growable: false);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<Spot> createSpot({
    required String name,
    required String address,
    required Price price,
    required SpotType spotType,
    required double lat,
    required double lng,
    required String hours,
    required List<String> facilities,
    required String note,
    required String contributor,
    required String deviceId,
    required Uint8List photoBytes,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots');
    final request = http.MultipartRequest('POST', uri)
      ..fields['name'] = name
      ..fields['address'] = address
      ..fields['price_category'] = price == Price.medium ? 'medium' : 'cheap'
      ..fields['spot_type'] = spotType.apiValue
      ..fields['device_id'] = deviceId
      ..fields['lat'] = lat.toString()
      ..fields['lng'] = lng.toString()
      ..fields['open_hours'] = hours
      ..fields['facilities'] = facilities.join(', ')
      ..fields['note'] = note
      ..fields['contributor_name'] = contributor;

    final filename = _isPng(photoBytes) ? 'spot.png' : 'spot.jpg';
    request.files.add(
      http.MultipartFile.fromBytes('photo', photoBytes, filename: filename),
    );

    try {
      final streamed = await _client.send(request).timeout(_timeout);
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode != 201 && response.statusCode != 200) {
        throw ApiException(_extractError(response.body, response.statusCode));
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        throw const ApiException('Respons server tidak valid saat menyimpan.');
      }
      return Spot.fromJson(body, currentDeviceId: deviceId);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal mengirim data ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<RatingUpdateResult> submitRating({
    required String spotId,
    required String deviceId,
    required AspectRating rating,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots/$spotId/ratings');
    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'device_id': deviceId,
              'wifi': rating.wifi,
              'power': rating.power,
              'comfort': rating.comfort,
              'price': rating.price,
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException(_extractError(response.body, response.statusCode));
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        throw const ApiException('Respons server tidak valid saat menilai.');
      }
      final rawSummary = body['rating_summary'];
      final rawMyRating = body['my_rating'];
      final parsedMyRating = AspectRating.tryFromJson(
        rawMyRating is Map<String, dynamic> ? rawMyRating : null,
      );
      return RatingUpdateResult(
        spotId: (body['spot_id'] ?? spotId).toString(),
        summary: RatingSummary.fromJson(
          rawSummary is Map<String, dynamic> ? rawSummary : null,
        ),
        myRating: parsedMyRating ?? rating,
      );
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal mengirim rating ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<void> deleteSpot({
    required String spotId,
    required String deviceId,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots/$spotId');
    try {
      final response = await _client
          .delete(uri, headers: {'X-Device-Id': deviceId})
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 204) {
        throw ApiException(_extractError(response.body, response.statusCode));
      }
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal menghapus spot di server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<void> reportSpot({
    required String spotId,
    required String reason,
    required String deviceId,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots/$spotId/reports');
    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'reason': reason, 'device_id': deviceId}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException(_extractError(response.body, response.statusCode));
      }
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal mengirim laporan ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  bool _isPng(Uint8List bytes) {
    const pngHeader = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < pngHeader.length) return false;
    for (var i = 0; i < pngHeader.length; i++) {
      if (bytes[i] != pngHeader[i]) return false;
    }
    return true;
  }

  String _extractError(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic> && decoded['detail'] is String) {
        return decoded['detail'] as String;
      }
    } on FormatException {
      // Abaikan jika respons bukan JSON.
    }
    return 'Permintaan gagal (kode $statusCode).';
  }
}
