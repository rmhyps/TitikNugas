import 'dart:math';

import 'package:flutter/material.dart';

import '../services/hours_parser.dart';
import '../services/location_service.dart';
import '../spot.dart';
import '../widgets/ui.dart';

const _favoriteColor = Color(0xFFE11D48);
const _starColor = Color(0xFFF59E0B);

enum _SortMode { defaultOrNearest, highestRating }

enum _VisitFilter {
  all('Semua'),
  visited('Sudah dikunjungi'),
  unvisited('Belum dikunjungi');

  const _VisitFilter(this.label);

  final String label;
}

enum _FacilityFilter {
  wifi('Wi-Fi'),
  power('Colokan'),
  ac('Ber-AC'),
  smokeFree('Bebas rokok'),
  quiet('Area tenang'),
  outdoor('Outdoor');

  const _FacilityFilter(this.label);

  final String label;

  bool matches(List<String> facilities) {
    for (final raw in facilities) {
      final item = raw.toLowerCase();
      switch (this) {
        case _FacilityFilter.wifi:
          if (item.contains('wi-fi') || item.contains('wifi')) return true;
        case _FacilityFilter.power:
          if (item.contains('colokan') || item.contains('listrik')) return true;
        case _FacilityFilter.ac:
          if (RegExp(r'\bac\b|ber-ac').hasMatch(item)) return true;
        case _FacilityFilter.smokeFree:
          if (item.contains('rokok')) return true;
        case _FacilityFilter.quiet:
          if (item.contains('tenang') || item.contains('hening')) return true;
        case _FacilityFilter.outdoor:
          if (item.contains('outdoor') || item.contains('teras')) return true;
      }
    }
    return false;
  }
}

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({
    super.key,
    required this.spots,
    required this.favoriteIds,
    required this.togglingVisitIds,
    required this.onToggleFavorite,
    required this.onToggleVisited,
    required this.onOpenSpot,
    required this.locationService,
    required this.onRefreshLocation,
    required this.onRefreshSpots,
    this.locationResult,
    this.loadingLocation = false,
    this.loadingSpots = false,
    this.spotsError,
  });

  final List<Spot> spots;
  final Set<String> favoriteIds;
  final Set<String> togglingVisitIds;
  final ValueChanged<String> onToggleFavorite;
  final ValueChanged<Spot> onToggleVisited;
  final ValueChanged<Spot> onOpenSpot;
  final LocationService locationService;
  final VoidCallback onRefreshLocation;
  final Future<void> Function() onRefreshSpots;
  final LocationResult? locationResult;
  final bool loadingLocation;
  final bool loadingSpots;
  final String? spotsError;

  @override
  State<DirectoryScreen> createState() => _DirectoryScreenState();
}

class _DirectoryScreenState extends State<DirectoryScreen> {
  static const _radiusOptionsKm = <double?>[null, 1, 3, 5];

  final _search = TextEditingController();
  SpotType? _spotType;
  Price? _price;
  double? _radiusKm;
  _SortMode _sortMode = _SortMode.defaultOrNearest;
  _VisitFilter _visitFilter = _VisitFilter.all;
  final Set<_FacilityFilter> _selectedFacilities = {};
  bool _onlyFavorites = false;
  bool _onlyOpenNow = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  int get _sheetFilterCount {
    var count = 0;
    if (_price != null) count++;
    if (_radiusKm != null) count++;
    if (_sortMode != _SortMode.defaultOrNearest) count++;
    if (_visitFilter != _VisitFilter.all) count++;
    count += _selectedFacilities.length;
    return count;
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _spotType = null;
      _price = null;
      _radiusKm = null;
      _sortMode = _SortMode.defaultOrNearest;
      _visitFilter = _VisitFilter.all;
      _selectedFacilities.clear();
      _onlyFavorites = false;
      _onlyOpenNow = false;
    });
  }

  double? _distanceFor(Spot spot) {
    final location = widget.locationResult;
    if (location == null || !location.hasCoordinates || !spot.hasCoordinates) {
      return null;
    }
    return widget.locationService.distanceMeters(
      location.lat!,
      location.lng!,
      spot.lat!,
      spot.lng!,
    );
  }

  Future<void> _openFilterSheet(bool hasGps) async {
    FocusScope.of(context).unfocus();
    Price? draftPrice = _price;
    double? draftRadius = _radiusKm;
    _SortMode draftSort = _sortMode;
    _VisitFilter draftVisit = _visitFilter;
    final draftFacilities = Set<_FacilityFilter>.from(_selectedFacilities);

    final applied = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.line,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Filter & Urutkan',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                draftPrice = null;
                                draftRadius = null;
                                draftSort = _SortMode.defaultOrNearest;
                                draftVisit = _VisitFilter.all;
                                draftFacilities.clear();
                              });
                            },
                            child: const Text('Reset'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text('Urutkan', style: sectionTitle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          _FilterChip(
                            label: hasGps ? 'Terdekat (GPS)' : 'Terbaru',
                            selected: draftSort == _SortMode.defaultOrNearest,
                            onPressed: () => setSheetState(
                              () => draftSort = _SortMode.defaultOrNearest,
                            ),
                          ),
                          _FilterChip(
                            label: 'Rating tertinggi',
                            selected: draftSort == _SortMode.highestRating,
                            onPressed: () => setSheetState(
                              () => draftSort = _SortMode.highestRating,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text('Status kunjungan', style: sectionTitle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          for (final mode in _VisitFilter.values)
                            _FilterChip(
                              label: mode.label,
                              selected: draftVisit == mode,
                              onPressed: () =>
                                  setSheetState(() => draftVisit = mode),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text('Rentang harga', style: sectionTitle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          _FilterChip(
                            label: 'Semua',
                            selected: draftPrice == null,
                            onPressed: () =>
                                setSheetState(() => draftPrice = null),
                          ),
                          for (final price in Price.values)
                            _FilterChip(
                              label: '${price.label} (${price.shortLabel})',
                              selected: draftPrice == price,
                              onPressed: () =>
                                  setSheetState(() => draftPrice = price),
                            ),
                        ],
                      ),
                      if (hasGps) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Radius dari lokasi saya',
                          style: sectionTitle,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 7,
                          runSpacing: 6,
                          children: [
                            for (final km in _radiusOptionsKm)
                              _FilterChip(
                                label: km == null
                                    ? 'Semua jarak'
                                    : '≤ ${km.toInt()} km',
                                selected: draftRadius == km,
                                onPressed: () =>
                                    setSheetState(() => draftRadius = km),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      const Text('Fasilitas', style: sectionTitle),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 6,
                        children: [
                          for (final facility in _FacilityFilter.values)
                            _FilterChip(
                              label: facility.label,
                              selected: draftFacilities.contains(facility),
                              onPressed: () => setSheetState(() {
                                if (!draftFacilities.add(facility)) {
                                  draftFacilities.remove(facility);
                                }
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        child: const Text('Terapkan filter'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (applied == true && mounted) {
      setState(() {
        _price = draftPrice;
        _radiusKm = draftRadius;
        _sortMode = draftSort;
        _visitFilter = draftVisit;
        _selectedFacilities
          ..clear()
          ..addAll(draftFacilities);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final hasGps = widget.locationResult?.hasCoordinates == true;
    final now = DateTime.now();

    final filtered = <(Spot, double?, OpenStatus?)>[];
    for (final spot in widget.spots) {
      if (_spotType != null && spot.spotType != _spotType) continue;
      if (_onlyFavorites && !widget.favoriteIds.contains(spot.id)) continue;
      if (_visitFilter == _VisitFilter.visited && !spot.isVisited) continue;
      if (_visitFilter == _VisitFilter.unvisited && spot.isVisited) continue;

      final openStatus = parseOpenStatus(spot.hours, now: now);
      if (_onlyOpenNow && openStatus?.isOpen != true) continue;

      final matchesPrice = _price == null || spot.price == _price;
      final matchesQuery =
          spot.name.toLowerCase().contains(query) ||
          spot.address.toLowerCase().contains(query);
      if (!matchesPrice || !matchesQuery) continue;

      if (_selectedFacilities.isNotEmpty) {
        final hasAll = _selectedFacilities.every(
          (filter) => filter.matches(spot.facilities),
        );
        if (!hasAll) continue;
      }

      final distance = _distanceFor(spot);
      if (hasGps && _radiusKm != null) {
        if (distance == null || distance > _radiusKm! * 1000) continue;
      }
      filtered.add((spot, distance, openStatus));
    }

    if (_sortMode == _SortMode.highestRating) {
      filtered.sort((a, b) {
        final sa = a.$1.ratingSummary;
        final sb = b.$1.ratingSummary;
        if (!sa.hasRatings && !sb.hasRatings) return 0;
        if (!sa.hasRatings) return 1;
        if (!sb.hasRatings) return -1;
        final cmpOverall = sb.overall!.compareTo(sa.overall!);
        if (cmpOverall != 0) return cmpOverall;
        return sb.count.compareTo(sa.count);
      });
    } else if (hasGps) {
      filtered.sort((a, b) {
        final distA = a.$2;
        final distB = b.$2;
        if (distA == null && distB == null) return 0;
        if (distA == null) return 1;
        if (distB == null) return -1;
        return distA.compareTo(distB);
      });
    }

    final bottomPadding = max(96.0, MediaQuery.paddingOf(context).bottom + 12);
    final filterCount = _sheetFilterCount;

    return PageWidth(
      child: RefreshIndicator(
        onRefresh: widget.onRefreshSpots,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(pageInset, 23, pageInset, 0),
              sliver: SliverList.list(
                children: [
                  const _DirectoryHeader(),
                  const SizedBox(height: 22),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Cari nama tempat atau lokasi',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus teks pencarian',
                              onPressed: () {
                                _search.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FilterTriggerChip(
                          activeCount: filterCount,
                          onPressed: () => _openFilterSheet(hasGps),
                        ),
                        const SizedBox(width: 7),
                        _FilterChip(
                          label: 'Semua',
                          selected:
                              _spotType == null &&
                              !_onlyFavorites &&
                              !_onlyOpenNow,
                          onPressed: () => setState(() {
                            _spotType = null;
                            _onlyFavorites = false;
                            _onlyOpenNow = false;
                          }),
                        ),
                        for (final type in SpotType.values) ...[
                          const SizedBox(width: 7),
                          _FilterChip(
                            label: type.label,
                            selected: _spotType == type,
                            onPressed: () => setState(
                              () => _spotType = _spotType == type ? null : type,
                            ),
                          ),
                        ],
                        const SizedBox(width: 7),
                        _FilterChip(
                          label: 'Buka sekarang',
                          selected: _onlyOpenNow,
                          onPressed: () =>
                              setState(() => _onlyOpenNow = !_onlyOpenNow),
                        ),
                        const SizedBox(width: 7),
                        _FilterChip(
                          label: 'Favorit',
                          selected: _onlyFavorites,
                          onPressed: () =>
                              setState(() => _onlyFavorites = !_onlyFavorites),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _LocationBar(
                    hasGps: hasGps,
                    loading: widget.loadingLocation,
                    message: widget.locationResult?.message,
                    onRefresh: widget.onRefreshLocation,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${filtered.length} rekomendasi',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      if (filterCount > 0 ||
                          _spotType != null ||
                          _onlyFavorites ||
                          _onlyOpenNow)
                        TextButton(
                          onPressed: _clearFilters,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text('Reset'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 11),
                ],
              ),
            ),
            if (widget.loadingSpots && widget.spots.isEmpty)
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: pageInset),
                sliver: SliverToBoxAdapter(child: _LoadingState()),
              )
            else if (widget.spotsError != null && widget.spots.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: pageInset),
                sliver: SliverToBoxAdapter(
                  child: _ErrorState(
                    message: widget.spotsError!,
                    onRetry: widget.onRefreshSpots,
                  ),
                ),
              )
            else if (widget.spots.isEmpty)
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: pageInset),
                sliver: SliverToBoxAdapter(child: _EmptyDirectory()),
              )
            else if (filtered.isEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: pageInset),
                sliver: SliverToBoxAdapter(
                  child: _EmptyResults(onClear: _clearFilters),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: pageInset),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final (spot, distance, openStatus) = filtered[index];
                    return _SpotCard(
                      spot: spot,
                      isFavorite: widget.favoriteIds.contains(spot.id),
                      togglingVisit: widget.togglingVisitIds.contains(spot.id),
                      openStatus: openStatus,
                      distanceLabel: distance == null
                          ? null
                          : widget.locationService.formatDistance(distance),
                      onToggleFavorite: () => widget.onToggleFavorite(spot.id),
                      onToggleVisited: () => widget.onToggleVisited(spot),
                      onTap: () => widget.onOpenSpot(spot),
                    );
                  },
                ),
              ),
            SliverToBoxAdapter(child: SizedBox(height: bottomPadding)),
          ],
        ),
      ),
    );
  }
}

class _DirectoryHeader extends StatelessWidget {
  const _DirectoryHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          height: 45,
          width: 45,
          decoration: BoxDecoration(
            color: AppColors.blue,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.coffee_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Titik Nugas',
                style: TextStyle(
                  fontSize: 25,
                  height: 1.12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Tempat nugas ramah kampus',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LocationBar extends StatelessWidget {
  const _LocationBar({
    required this.hasGps,
    required this.loading,
    required this.onRefresh,
    this.message,
  });

  final bool hasGps;
  final bool loading;
  final String? message;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final text = loading
        ? 'Mencari lokasi GPS...'
        : hasGps
        ? 'GPS aktif'
        : (message ?? 'GPS belum aktif');

    return Row(
      children: [
        Icon(
          hasGps ? Icons.my_location_rounded : Icons.location_off_outlined,
          size: 16,
          color: hasGps ? AppColors.blue : AppColors.muted,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: hasGps ? AppColors.blue : AppColors.muted,
            ),
          ),
        ),
        TextButton(
          onPressed: loading ? null : onRefresh,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(hasGps ? 'Perbarui' : 'Aktifkan GPS'),
        ),
      ],
    );
  }
}

class _FilterTriggerChip extends StatelessWidget {
  const _FilterTriggerChip({
    required this.activeCount,
    required this.onPressed,
  });

  final int activeCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final active = activeCount > 0;
    return ActionChip(
      onPressed: onPressed,
      avatar: Icon(
        Icons.tune_rounded,
        size: 16,
        color: active ? Colors.white : AppColors.ink,
      ),
      label: Text(active ? 'Filter ($activeCount)' : 'Filter'),
      labelPadding: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      backgroundColor: active ? AppColors.blue : Colors.white,
      labelStyle: TextStyle(
        color: active ? Colors.white : AppColors.ink,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      side: BorderSide(color: active ? AppColors.blue : AppColors.line),
      shape: const StadiumBorder(),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onPressed(),
      showCheckmark: false,
      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      backgroundColor: Colors.white,
      selectedColor: AppColors.ink,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.muted,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      side: BorderSide(color: selected ? AppColors.ink : AppColors.line),
      shape: const StadiumBorder(),
    );
  }
}

class _SpotCard extends StatelessWidget {
  const _SpotCard({
    required this.spot,
    required this.isFavorite,
    required this.togglingVisit,
    required this.onToggleFavorite,
    required this.onToggleVisited,
    required this.onTap,
    this.openStatus,
    this.distanceLabel,
  });

  final Spot spot;
  final bool isFavorite;
  final bool togglingVisit;
  final OpenStatus? openStatus;
  final String? distanceLabel;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleVisited;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.line),
        borderRadius: BorderRadius.circular(19),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 2.16,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SpotCover(spot: spot),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _CoverLabel(
                      text: '${spot.price.label} · ${spot.price.shortLabel}',
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (openStatus != null) ...[
                          _CoverLabel(
                            text: openStatus!.label,
                            backgroundColor: openStatus!.isOpen
                                ? const Color(0xE615803D)
                                : const Color(0xE6475569),
                          ),
                          const SizedBox(width: 6),
                        ] else if (spot.isOwn) ...[
                          const _CoverLabel(text: 'Milik kamu'),
                          const SizedBox(width: 6),
                        ],
                        Material(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onToggleFavorite,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                isFavorite
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 18,
                                color: isFavorite
                                    ? _favoriteColor
                                    : AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SpotTypeBadge(spotType: spot.spotType),
                      const Spacer(),
                      _VisitPillButton(
                        isVisited: spot.isVisited,
                        loading: togglingVisit,
                        onTap: onToggleVisited,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          spot.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 22,
                        color: AppColors.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        size: 16,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          spot.address,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (spot.facilities.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FacilityTags(facilities: spot.facilities.take(3).toList()),
                  ],
                  const SizedBox(height: 11),
                  const Divider(height: 1, color: AppColors.line),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          spot.isOwn
                              ? 'Rekomendasi kamu'
                              : (spot.contributor.isEmpty
                                    ? 'Dari kontributor'
                                    : 'Dari ${spot.contributor}'),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      if (spot.ratingSummary.hasRatings) ...[
                        const Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: _starColor,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${RatingSummary.formatScore(spot.ratingSummary.overall!)} '
                          '(${spot.ratingSummary.count})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        if (distanceLabel != null) const SizedBox(width: 10),
                      ],
                      if (distanceLabel != null)
                        Text(
                          distanceLabel!,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.blue,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisitPillButton extends StatelessWidget {
  const _VisitPillButton({
    required this.isVisited,
    required this.loading,
    required this.onTap,
  });

  final bool isVisited;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = isVisited ? const Color(0xFFDCFCE7) : AppColors.background;
    final border = isVisited ? const Color(0xFF86EFAC) : AppColors.line;
    final fg = isVisited ? const Color(0xFF15803D) : AppColors.muted;

    return Material(
      color: bg,
      shape: StadiumBorder(side: BorderSide(color: border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: loading ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading)
                SizedBox(
                  width: 13,
                  height: 13,
                  child: CircularProgressIndicator(strokeWidth: 1.8, color: fg),
                )
              else
                Icon(
                  isVisited
                      ? Icons.check_circle_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 14,
                  color: fg,
                ),
              const SizedBox(width: 5),
              Text(
                isVisited ? 'Sudah' : 'Belum',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoverLabel extends StatelessWidget {
  const _CoverLabel({required this.text, this.backgroundColor});

  final String text;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? AppColors.ink.withValues(alpha: 0.91),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Column(
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 14),
          Text(
            'Memuat daftar spot...',
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, size: 36, color: AppColors.blue),
          const SizedBox(height: 10),
          const Text('Gagal memuat direktori', style: sectionTitle),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }
}

class _EmptyDirectory extends StatelessWidget {
  const _EmptyDirectory();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Column(
        children: [
          Icon(Icons.coffee_outlined, size: 34, color: AppColors.blue),
          SizedBox(height: 9),
          Text('Belum ada spot terdaftar', style: sectionTitle),
          SizedBox(height: 5),
          Text(
            'Ketuk tombol + di bawah untuk menambahkan rekomendasi tempat nugas pertama.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(Icons.search_off_rounded, size: 34, color: AppColors.blue),
          const SizedBox(height: 9),
          const Text('Spot belum ditemukan', style: sectionTitle),
          const SizedBox(height: 5),
          const Text(
            'Coba ubah kata kunci atau reset filter yang aktif.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 7),
          TextButton(
            onPressed: onClear,
            child: const Text('Hapus pencarian dan filter'),
          ),
        ],
      ),
    );
  }
}
