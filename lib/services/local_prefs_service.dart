import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan token sesi login dan daftar favorit secara lokal di perangkat.
class LocalPrefsService {
  const LocalPrefsService();

  static const _authTokenKey = 'titik_nugas_auth_token';
  static const _favoritesPrefix = 'titik_nugas_favorite_ids_';

  Future<String?> loadAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_authTokenKey);
    if (token == null || token.trim().isEmpty) return null;
    return token;
  }

  Future<void> saveAuthToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_authTokenKey, token);
  }

  Future<void> clearAuthToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_authTokenKey);
  }

  Future<Set<String>> loadFavoriteIds(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final list =
        prefs.getStringList('$_favoritesPrefix$userId') ?? const <String>[];
    return list.toSet();
  }

  Future<void> saveFavoriteIds(String userId, Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      '$_favoritesPrefix$userId',
      ids.toList(growable: false),
    );
  }
}
