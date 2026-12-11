import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../spot.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get isUnauthorized => statusCode == 401;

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
  static const _userAgent = 'TitikNugasApp/0.4.0';

  final http.Client _client;
  final String baseUrl;

  Map<String, String> _headers({String? token, bool json = false}) {
    return {
      'User-Agent': _userAgent,
      if (json) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<AuthSession> register({
    required String username,
    required String password,
    required String name,
    required String studyProgram,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/register');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'username': username.trim(),
              'password': password,
              'name': name.trim(),
              'study_program': studyProgram.trim(),
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 201 && response.statusCode != 200) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      return _parseAuthSession(response.body);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/login');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(json: true),
            body: jsonEncode({
              'username': username.trim(),
              'password': password,
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      return _parseAuthSession(response.body);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<AuthUser> fetchMe({required String token}) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/me');
    try {
      final response = await _client
          .get(uri, headers: _headers(token: token))
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> ||
          body['user'] is! Map<String, dynamic>) {
        throw const ApiException('Respons profil dari server tidak valid.');
      }
      return AuthUser.fromJson(body['user'] as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<AuthUser> updateProfile({
    required String token,
    required String name,
    required String studyProgram,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/auth/profile');
    try {
      final response = await _client
          .patch(
            uri,
            headers: _headers(token: token, json: true),
            body: jsonEncode({
              'name': name.trim(),
              'study_program': studyProgram.trim(),
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> ||
          body['user'] is! Map<String, dynamic>) {
        throw const ApiException('Respons pembaruan profil tidak valid.');
      }
      return AuthUser.fromJson(body['user'] as Map<String, dynamic>);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal memperbarui profil. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<List<Spot>> fetchSpots({
    required String token,
    required String currentUserId,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots');
    try {
      final response = await _client
          .get(uri, headers: _headers(token: token))
          .timeout(_timeout);
      if (response.statusCode != 200) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> || body['items'] is! List) {
        throw const ApiException('Format respons server tidak sesuai.');
      }
      final items = body['items'] as List;
      return items
          .whereType<Map<String, dynamic>>()
          .map((item) => Spot.fromJson(item, currentUserId: currentUserId))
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
    required String token,
    required String currentUserId,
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
    required Uint8List photoBytes,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots');
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(_headers(token: token))
      ..fields['name'] = name
      ..fields['address'] = address
      ..fields['price_category'] = price == Price.medium ? 'medium' : 'cheap'
      ..fields['spot_type'] = spotType.apiValue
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
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        throw const ApiException('Respons server tidak valid saat menyimpan.');
      }
      return Spot.fromJson(body, currentUserId: currentUserId);
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal mengirim data ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<RatingUpdateResult> submitRating({
    required String token,
    required String spotId,
    required AspectRating rating,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots/$spotId/ratings');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(token: token, json: true),
            body: jsonEncode({
              'wifi': rating.wifi,
              'power': rating.power,
              'comfort': rating.comfort,
              'price': rating.price,
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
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

  Future<VisitUpdateResult> setSpotVisited({
    required String token,
    required String spotId,
    required bool visited,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots/$spotId/visit');
    try {
      final response = visited
          ? await _client
                .post(uri, headers: _headers(token: token))
                .timeout(_timeout)
          : await _client
                .delete(uri, headers: _headers(token: token))
                .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        throw const ApiException('Respons server tidak valid.');
      }
      final visitedAtRaw = body['visited_at'] as String?;
      return VisitUpdateResult(
        spotId: (body['spot_id'] ?? spotId).toString(),
        isVisited: body['is_visited'] == true,
        visitedAt: visitedAtRaw != null
            ? DateTime.tryParse(visitedAtRaw)
            : null,
      );
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal memperbarui status kunjungan. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  Future<void> deleteSpot({
    required String token,
    required String spotId,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots/$spotId');
    try {
      final response = await _client
          .delete(uri, headers: _headers(token: token))
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 204) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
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
    required String token,
    required String spotId,
    required String reason,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1/spots/$spotId/reports');
    try {
      final response = await _client
          .post(
            uri,
            headers: _headers(token: token, json: true),
            body: jsonEncode({'reason': reason}),
          )
          .timeout(_timeout);
      if (response.statusCode != 200 && response.statusCode != 201) {
        throw ApiException(
          _extractError(response.body, response.statusCode),
          statusCode: response.statusCode,
        );
      }
    } on ApiException {
      rethrow;
    } on Exception {
      throw const ApiException(
        'Gagal mengirim laporan ke server. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  AuthSession _parseAuthSession(String responseBody) {
    final body = jsonDecode(responseBody);
    if (body is! Map<String, dynamic> ||
        body['token'] is! String ||
        body['user'] is! Map<String, dynamic>) {
      throw const ApiException('Respons autentikasi server tidak valid.');
    }
    return AuthSession(
      token: body['token'] as String,
      user: AuthUser.fromJson(body['user'] as Map<String, dynamic>),
    );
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
      if (decoded is Map<String, dynamic>) {
        final detail = decoded['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail;
        }
        if (detail is List && detail.isNotEmpty) {
          final first = detail.first;
          if (first is Map<String, dynamic> && first['msg'] is String) {
            return first['msg'] as String;
          }
        }
      }
    } on FormatException {
      // Abaikan jika respons bukan JSON.
    }
    return 'Permintaan gagal (kode $statusCode).';
  }
}
