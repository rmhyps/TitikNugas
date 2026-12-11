import 'package:flutter/material.dart';

import 'screens/add_spot_screen.dart';
import 'screens/auth_screen.dart';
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
      home: const _AuthGate(),
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  final _prefsService = const LocalPrefsService();
  final _apiService = ApiService();

  AuthSession? _session;
  bool _checkingSession = true;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _checkingSession = true;
      _restoreError = null;
    });
    final token = await _prefsService.loadAuthToken();
    if (!mounted) return;
    if (token == null) {
      setState(() {
        _session = null;
        _checkingSession = false;
      });
      return;
    }

    try {
      final user = await _apiService.fetchMe(token: token);
      if (!mounted) return;
      setState(() {
        _session = AuthSession(token: token, user: user);
        _checkingSession = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.isUnauthorized) {
        await _prefsService.clearAuthToken();
        if (!mounted) return;
        setState(() {
          _session = null;
          _checkingSession = false;
        });
      } else {
        setState(() {
          _checkingSession = false;
          _restoreError = error.message;
        });
      }
    }
  }

  Future<void> _onAuthenticated(AuthSession session) async {
    await _prefsService.saveAuthToken(session.token);
    if (!mounted) return;
    setState(() {
      _session = session;
      _restoreError = null;
    });
  }

  Future<void> _logout() async {
    await _prefsService.clearAuthToken();
    if (!mounted) return;
    setState(() {
      _session = null;
      _restoreError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingSession) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text(
                'Memeriksa sesi login...',
                style: TextStyle(color: AppColors.muted),
              ),
            ],
          ),
        ),
      );
    }

    if (_restoreError != null) {
      return Scaffold(
        body: SafeArea(
          child: PageWidth(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(pageInset),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        size: 38,
                        color: AppColors.blue,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Gagal memulihkan sesi',
                        textAlign: TextAlign.center,
                        style: sectionTitle,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _restoreError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _restoreSession,
                        child: const Text('Coba lagi'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _logout,
                        child: const Text('Masuk dengan akun lain'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final session = _session;
    if (session == null) {
      return AuthScreen(
        apiService: _apiService,
        onAuthenticated: _onAuthenticated,
      );
    }

    return _HomeScreen(
      key: ValueKey(session.user.id),
      session: session,
      apiService: _apiService,
      prefsService: _prefsService,
      onLogout: _logout,
    );
  }
}

class _HomeScreen extends StatefulWidget {
  const _HomeScreen({
    super.key,
    required this.session,
    required this.apiService,
    required this.prefsService,
    required this.onLogout,
  });

  final AuthSession session;
  final ApiService apiService;
  final LocalPrefsService prefsService;
  final VoidCallback onLogout;

  @override
  State<_HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<_HomeScreen> {
  final _locationService = const LocationService();

  late AuthUser _user = widget.session.user;
  List<Spot> _spots = const [];
  Set<String> _favoriteIds = const {};
  final Set<String> _togglingVisitIds = {};
  LocationResult? _locationResult;
  bool _loadingLocation = false;
  bool _loadingSpots = true;
  String? _spotsError;
  int _tab = 0;

  String get _token => widget.session.token;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _refreshLocation();
  }

  Future<void> _bootstrap() async {
    final favorites = await widget.prefsService.loadFavoriteIds(_user.id);
    if (!mounted) return;
    setState(() => _favoriteIds = favorites);
    await _refreshSpots();
  }

  bool _handleUnauthorized(Object error) {
    if (error is ApiException && error.isUnauthorized) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sesi login berakhir. Silakan masuk kembali.'),
          ),
        );
      }
      widget.onLogout();
      return true;
    }
    return false;
  }

  Future<void> _toggleFavorite(String spotId) async {
    final updated = Set<String>.from(_favoriteIds);
    if (!updated.add(spotId)) {
      updated.remove(spotId);
    }
    setState(() => _favoriteIds = updated);
    await widget.prefsService.saveFavoriteIds(_user.id, updated);
  }

  Future<void> _refreshSpots() async {
    if (mounted) {
      setState(() {
        _loadingSpots = true;
        _spotsError = null;
      });
    }
    try {
      final spots = await widget.apiService.fetchSpots(
        token: _token,
        currentUserId: _user.id,
      );
      if (!mounted) return;
      setState(() {
        _spots = spots;
        _loadingSpots = false;
      });
    } on Exception catch (error) {
      if (_handleUnauthorized(error)) return;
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

  Future<VisitUpdateResult> _setSpotVisited(Spot spot, bool visited) async {
    setState(() => _togglingVisitIds.add(spot.id));
    try {
      final result = await widget.apiService.setSpotVisited(
        token: _token,
        spotId: spot.id,
        visited: visited,
      );
      if (mounted) {
        setState(() {
          _togglingVisitIds.remove(spot.id);
          _spots = _spots
              .map(
                (item) => item.id == spot.id
                    ? item.copyWith(
                        isVisited: result.isVisited,
                        visitedAt: result.visitedAt,
                        clearVisitedAt: !result.isVisited,
                      )
                    : item,
              )
              .toList();
        });
        ScaffoldMessenger.of(context).removeCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.isVisited
                  ? '“${spot.name}” ditandai sudah dikunjungi.'
                  : 'Status kunjungan “${spot.name}” dibatalkan.',
            ),
          ),
        );
      }
      return result;
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _togglingVisitIds.remove(spot.id));
      }
      if (!_handleUnauthorized(error) && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
      rethrow;
    }
  }

  Future<void> _toggleVisitedFromCard(Spot spot) async {
    if (_togglingVisitIds.contains(spot.id)) return;
    try {
      await _setSpotVisited(spot, !spot.isVisited);
    } on Exception {
      // Pesan error sudah ditampilkan lewat SnackBar.
    }
  }

  Future<void> _addSpot() async {
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).removeCurrentSnackBar();

    final spot = await Navigator.of(context).push<Spot>(
      MaterialPageRoute(
        builder: (_) => AddSpotScreen(
          onSubmit: (input) => widget.apiService.createSpot(
            token: _token,
            currentUserId: _user.id,
            name: input.name,
            address: input.address,
            price: input.price,
            spotType: input.spotType,
            lat: input.lat,
            lng: input.lng,
            hours: input.hours,
            facilities: input.facilities,
            note: input.note,
            contributor: input.isAnonymous ? 'Anonim' : _user.name,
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
    try {
      final result = await widget.apiService.submitRating(
        token: _token,
        spotId: spot.id,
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
    } on Exception catch (error) {
      _handleUnauthorized(error);
      rethrow;
    }
  }

  Future<void> _reportSpot(Spot spot, String reason) async {
    try {
      await widget.apiService.reportSpot(
        token: _token,
        spotId: spot.id,
        reason: reason,
      );
    } on Exception catch (error) {
      _handleUnauthorized(error);
      rethrow;
    }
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
          onToggleVisited: (visited) => _setSpotVisited(spot, visited),
          onRate: (rating) => _rateSpot(spot, rating),
          onReport: (reason) => _reportSpot(spot, reason),
        ),
      ),
    );
    if (!mounted || deleted != true) return;

    try {
      await widget.apiService.deleteSpot(token: _token, spotId: spot.id);
      if (!mounted) return;
      setState(() {
        _spots = _spots.where((item) => item.id != spot.id).toList();
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Rekomendasi dihapus.')));
    } on Exception catch (error) {
      if (_handleUnauthorized(error)) return;
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _saveProfile(String name, String studyProgram) async {
    try {
      final updated = await widget.apiService.updateProfile(
        token: _token,
        name: name,
        studyProgram: studyProgram,
      );
      if (!mounted) return;
      setState(() => _user = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui.')),
      );
    } on Exception catch (error) {
      if (_handleUnauthorized(error)) return;
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  List<Spot> get _visitedSpots {
    final visited = _spots.where((spot) => spot.isVisited).toList();
    visited.sort((a, b) {
      final da = a.visitedAt;
      final db = b.visitedAt;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    return visited;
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
              togglingVisitIds: _togglingVisitIds,
              onToggleFavorite: _toggleFavorite,
              onToggleVisited: _toggleVisitedFromCard,
              onOpenSpot: _openSpot,
              locationResult: _locationResult,
              loadingLocation: _loadingLocation,
              locationService: _locationService,
              onRefreshLocation: _refreshLocation,
              loadingSpots: _loadingSpots,
              spotsError: _spotsError,
              onRefreshSpots: _refreshSpots,
            ),
            ProfileScreen(
              user: _user,
              visitedSpots: _visitedSpots,
              onSave: _saveProfile,
              onOpenSpot: _openSpot,
              onLogout: widget.onLogout,
            ),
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
