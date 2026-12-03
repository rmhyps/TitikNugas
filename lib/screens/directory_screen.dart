import 'dart:math';

import 'package:flutter/material.dart';

import '../services/location_service.dart';
import '../spot.dart';
import '../widgets/ui.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({
    super.key,
    required this.spots,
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

enum _SortMode { defaultOrNearest, highestRating }

class _DirectoryScreenState extends State<DirectoryScreen> {
  static const _radiusOptionsKm = <double?>[null, 1, 3, 5];

  final _search = TextEditingController();
  Price? _price;
  double? _radiusKm;
  _SortMode _sortMode = _SortMode.defaultOrNearest;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _price = null;
      _radiusKm = null;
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

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final hasGps = widget.locationResult?.hasCoordinates == true;

    final filtered = <(Spot, double?)>[];
    for (final spot in widget.spots) {
      final matchesPrice = _price == null || spot.price == _price;
      final matchesQuery =
          spot.name.toLowerCase().contains(query) ||
          spot.address.toLowerCase().contains(query);
      if (!matchesPrice || !matchesQuery) continue;

      final distance = _distanceFor(spot);
      if (hasGps && _radiusKm != null) {
        if (distance == null || distance > _radiusKm! * 1000) continue;
      }
      filtered.add((spot, distance));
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
                  Wrap(
                    spacing: 7,
                    runSpacing: 2,
                    children: [
                      _FilterChip(
                        label: 'Semua',
                        selected: _price == null,
                        onPressed: () => setState(() => _price = null),
                      ),
                      for (final price in Price.values)
                        _FilterChip(
                          label: '${price.label} (${price.shortLabel})',
                          selected: _price == price,
                          onPressed: () => setState(() => _price = price),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _LocationBar(
                    hasGps: hasGps,
                    loading: widget.loadingLocation,
                    message: widget.locationResult?.message,
                    onRefresh: widget.onRefreshLocation,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 7,
                    runSpacing: 2,
                    children: [
                      _FilterChip(
                        label: hasGps ? 'Urut: Terdekat' : 'Urut: Terbaru',
                        selected: _sortMode == _SortMode.defaultOrNearest,
                        onPressed: () => setState(
                          () => _sortMode = _SortMode.defaultOrNearest,
                        ),
                      ),
                      _FilterChip(
                        label: 'Urut: Rating tertinggi',
                        selected: _sortMode == _SortMode.highestRating,
                        onPressed: () =>
                            setState(() => _sortMode = _SortMode.highestRating),
                      ),
                    ],
                  ),
                  if (hasGps) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      runSpacing: 2,
                      children: [
                        for (final km in _radiusOptionsKm)
                          _FilterChip(
                            label: km == null
                                ? 'Semua jarak'
                                : '≤ ${km.toInt()} km',
                            selected: _radiusKm == km,
                            onPressed: () => setState(() => _radiusKm = km),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 15),
                  Text(
                    '${filtered.length} rekomendasi',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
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
                    final (spot, distance) = filtered[index];
                    return _SpotCard(
                      spot: spot,
                      distanceLabel: distance == null
                          ? null
                          : widget.locationService.formatDistance(distance),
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
    required this.onTap,
    this.distanceLabel,
  });

  final Spot spot;
  final String? distanceLabel;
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
                  if (spot.isOwn)
                    const Positioned(
                      top: 12,
                      right: 12,
                      child: _CoverLabel(text: 'Milik kamu'),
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
                          color: Color(0xFFF59E0B),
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

class _CoverLabel extends StatelessWidget {
  const _CoverLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.91),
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
            'Coba kata kunci lain atau tampilkan semua harga.',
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
