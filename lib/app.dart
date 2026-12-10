import 'package:flutter/material.dart';

import 'screens/add_spot_screen.dart';
import 'screens/directory_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/spot_detail_screen.dart';
import 'services/api_service.dart';
import 'services/local_prefs_service.dart';
import 'services/location_service.dart';
import 'spot.dart';
import 'widgets/ui.dart';

class TitikNugasApp extends StatelessWidget {
  const TitikNugasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    return MaterialApp(
      title: 'Titik Nugas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Inter',
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.blue).copyWith(
          primary: AppColors.blue,
          onPrimary: Colors.white,
          surface: Colors.white,
          onSurface: AppColors.ink,
          onSurfaceVariant: AppColors.muted,
          outline: AppColors.line,
          outlineVariant: AppColors.line,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.ink,
          titleTextStyle: TextStyle(
            fontFamily: 'Inter',
            color: AppColors.ink,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppColors.line),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            shape: shape,
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      home: const _HomeScreen(),
    );
  }
}

class _HomeScreen extends StatefulWidget {
  const _HomeScreen();

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  final _locationService = const LocationService();
  final _prefsService = const LocalPrefsService();
  final _apiService = ApiService();

  List<Spot> _spots = const [];
  Set<String> _favoriteIds = const {};
  String _deviceId = '';
  ContributorProfile _profile = const ContributorProfile();
  LocationResult? _locationResult;
  bool _loadingLocation = false;
  bool _loadingSpots = true;
  String? _spotsError;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _refreshLocation();
  }

  Future<void> _bootstrap() async {
    final deviceId = await _prefsService.getOrCreateDeviceId();
    final profile = await _prefsService.loadProfile();
    final favorites = await _prefsService.loadFavoriteIds();
    if (!mounted) return;
    setState(() {
      _deviceId = deviceId;
      _profile = profile;
      _favoriteIds = favorites;
    });
    await _refreshSpots();
  }

  Future<void> _toggleFavorite(String spotId) async {
    final updated = Set<String>.from(_favoriteIds);
    if (!updated.add(spotId)) {
      updated.remove(spotId);
    }
    setState(() => _favoriteIds = updated);
    await _prefsService.saveFavoriteIds(updated);
  }

  Future<void> _refreshSpots() async {
    if (_deviceId.isEmpty) {
      _deviceId = await _prefsService.getOrCreateDeviceId();
    }
    if (mounted) {
      setState(() {
        _loadingSpots = true;
        _spotsError = null;
      });
    }
    try {
      final spots = await _apiService.fetchSpots(currentDeviceId: _deviceId);
      if (!mounted) return;
      setState(() {
        _spots = spots;
        _loadingSpots = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingSpots = false;
        _spotsError = error.toString();
      });
    }
  }

  Future<void> _refreshLocation() async {
    setState(() => _loadingLocation = true);
    final result = await _locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() {
      _locationResult = result;
      _loadingLocation = false;
    });
  }

  void _selectTab(int tab) {
    FocusScope.of(context).unfocus();
    setState(() => _tab = tab);
  }

  Future<void> _addSpot() async {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    if (_deviceId.isEmpty) {
      _deviceId = await _prefsService.getOrCreateDeviceId();
      if (!mounted) return;
    }

    final spot = await Navigator.of(context).push<Spot>(
      MaterialPageRoute(
        builder: (_) => AddSpotScreen(
          onSubmit: (input) => _apiService.createSpot(
            name: input.name,
            address: input.address,
            price: input.price,
            spotType: input.spotType,
            lat: input.lat,
            lng: input.lng,
            hours: input.hours,
            facilities: input.facilities,
            note: input.note,
            contributor: input.isAnonymous ? 'Anonim' : _profile.name,
            deviceId: _deviceId,
            photoBytes: input.photoBytes,
          ),
        ),
      ),
    );
    if (!mounted || spot == null) return;
    setState(() {
      _spots = [spot, ..._spots];
      _tab = 0;
    });
    await _openSpot(spot, added: true);
  }

  Future<RatingUpdateResult> _rateSpot(Spot spot, AspectRating rating) async {
    if (_deviceId.isEmpty) {
      _deviceId = await _prefsService.getOrCreateDeviceId();
    }
    final result = await _apiService.submitRating(
      spotId: spot.id,
      deviceId: _deviceId,
      rating: rating,
    );
    if (mounted) {
      setState(() {
        _spots = _spots
            .map(
              (item) => item.id == spot.id
                  ? item.copyWith(
                      ratingSummary: result.summary,
                      myRating: result.myRating,
                    )
                  : item,
            )
            .toList();
      });
    }
    return result;
  }

  Future<void> _reportSpot(Spot spot, String reason) async {
    if (_deviceId.isEmpty) {
      _deviceId = await _prefsService.getOrCreateDeviceId();
    }
    await _apiService.reportSpot(
      spotId: spot.id,
      reason: reason,
      deviceId: _deviceId,
    );
  }

  Future<void> _openSpot(Spot spot, {bool added = false}) async {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SpotDetailScreen(
          spot: spot,
          added: added,
          isFavorite: _favoriteIds.contains(spot.id),
          onToggleFavorite: () => _toggleFavorite(spot.id),
          onRate: (rating) => _rateSpot(spot, rating),
          onReport: (reason) => _reportSpot(spot, reason),
        ),
      ),
    );
    if (!mounted || deleted != true) return;

    try {
      await _apiService.deleteSpot(spotId: spot.id, deviceId: _deviceId);
      if (!mounted) return;
      setState(() {
        _spots = _spots.where((item) => item.id != spot.id).toList();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Rekomendasi dihapus.')));
    } on Exception catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _saveProfile(ContributorProfile profile) async {
    await _prefsService.saveProfile(profile);
    if (!mounted) return;
    setState(() => _profile = profile);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profil disimpan di perangkat.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: _tab,
          children: [
            DirectoryScreen(
              spots: _spots,
              favoriteIds: _favoriteIds,
              onToggleFavorite: _toggleFavorite,
              onOpenSpot: _openSpot,
              locationResult: _locationResult,
              loadingLocation: _loadingLocation,
              locationService: _locationService,
              onRefreshLocation: _refreshLocation,
              loadingSpots: _loadingSpots,
              spotsError: _spotsError,
              onRefreshSpots: _refreshSpots,
            ),
            ProfileScreen(profile: _profile, onSave: _saveProfile),
          ],
        ),
      ),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : _FloatingNavBar(
              selectedTab: _tab,
              onSelectTab: _selectTab,
              onAddSpot: _addSpot,
            ),
    );
  }
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({
    required this.selectedTab,
    required this.onSelectTab,
    required this.onAddSpot,
  });

  final int selectedTab;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onAddSpot;

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder();

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: DecoratedBox(
              decoration: const ShapeDecoration(
                shape: shape,
                shadows: [
                  BoxShadow(
                    color: Color(0x1416223B),
                    blurRadius: 24,
                    offset: Offset(0, 8),
                  ),
                  BoxShadow(
                    color: Color(0x0D16223B),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.white,
                shape: shape,
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TabButton(
                          label: 'Direktori',
                          icon: Icons.home_outlined,
                          selected: selectedTab == 0,
                          onTap: () => onSelectTab(0),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: IconButton.filled(
                          onPressed: onAddSpot,
                          tooltip: 'Tambah rekomendasi',
                          icon: const Icon(Icons.add_rounded, size: 28),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            foregroundColor: Colors.white,
                            fixedSize: const Size.square(50),
                            shape: const CircleBorder(),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _TabButton(
                          label: 'Profil',
                          icon: Icons.person_outline_rounded,
                          selected: selectedTab == 1,
                          onTap: () => onSelectTab(1),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final targetColor = selected ? AppColors.blue : AppColors.muted;
    return Semantics(
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 5),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: targetColor),
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            builder: (context, color, child) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: color, size: 22),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
