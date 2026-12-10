import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../spot.dart';

/// Menyimpan identitas perangkat anonim dan profil kontributor secara lokal.
class LocalPrefsService {
  const LocalPrefsService();

  static const _deviceIdKey = 'titik_nugas_device_id';
  static const _nameKey = 'titik_nugas_profile_name';
  static const _programKey = 'titik_nugas_profile_program';
  static const _favoritesKey = 'titik_nugas_favorite_ids';

  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing;
    }

    final random = Random.secure();
    final suffix = List.generate(
      12,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
    final generated = 'tn-${DateTime.now().microsecondsSinceEpoch}-$suffix';
    await prefs.setString(_deviceIdKey, generated);
    return generated;
  }

  Future<ContributorProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return ContributorProfile(
      name: prefs.getString(_nameKey) ?? '',
      studyProgram: prefs.getString(_programKey) ?? '',
    );
  }

  Future<void> saveProfile(ContributorProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, profile.name);
    await prefs.setString(_programKey, profile.studyProgram);
  }

  Future<Set<String>> loadFavoriteIds() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_favoritesKey) ?? const <String>[];
    return list.toSet();
  }

  Future<void> saveFavoriteIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_favoritesKey, ids.toList(growable: false));
  }
}
