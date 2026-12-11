import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/hours_parser.dart';
import '../spot.dart';
import '../widgets/ui.dart';

const _starColor = Color(0xFFF59E0B);
const _favoriteColor = Color(0xFFE11D48);

class SpotDetailScreen extends StatefulWidget {
  const SpotDetailScreen({
    super.key,
    required this.spot,
    this.added = false,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.onToggleVisited,
    this.onRate,
    this.onReport,
  });

  final Spot spot;
  final bool added;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final Future<VisitUpdateResult> Function(bool visited)? onToggleVisited;
  final Future<RatingUpdateResult> Function(AspectRating rating)? onRate;
  final Future<void> Function(String reason)? onReport;

  @override
  State<SpotDetailScreen> createState() => _SpotDetailScreenState();
}

class _SpotDetailScreenState extends State<SpotDetailScreen> {
  late bool _isFavorite = widget.isFavorite;
  late bool _isVisited = widget.spot.isVisited;
  late DateTime? _visitedAt = widget.spot.visitedAt;
  bool _togglingVisit = false;
  late RatingSummary _summary = widget.spot.ratingSummary;
  late AspectRating? _myRating = widget.spot.myRating;

  late int _wifi = widget.spot.myRating?.wifi ?? 0;
  late int _power = widget.spot.myRating?.power ?? 0;
  late int _comfort = widget.spot.myRating?.comfort ?? 0;
  late int _price = widget.spot.myRating?.price ?? 0;
  bool _submitting = false;

  bool get _canSubmit =>
      !_submitting && _wifi > 0 && _power > 0 && _comfort > 0 && _price > 0;

  void _handleToggleFavorite() {
    widget.onToggleFavorite?.call();
    setState(() => _isFavorite = !_isFavorite);
  }

  Future<void> _handleToggleVisited() async {
    final onToggleVisited = widget.onToggleVisited;
    if (onToggleVisited == null || _togglingVisit) return;

    setState(() => _togglingVisit = true);
    try {
      final result = await onToggleVisited(!_isVisited);
      if (!mounted) return;
      setState(() {
        _isVisited = result.isVisited;
        _visitedAt = result.visitedAt;
        _togglingVisit = false;
      });
    } on Exception {
      if (mounted) setState(() => _togglingVisit = false);
    }
  }

  Future<void> _openGoogleMaps() async {
    final spot = widget.spot;
    if (!spot.hasCoordinates) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${spot.lat},${spot.lng}',
    );
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak dapat membuka Google Maps.')),
      );
    }
  }

  Future<void> _submitRating() async {
    final onRate = widget.onRate;
    if (onRate == null || !_canSubmit) return;

    final wasExisting = _myRating != null;
    setState(() => _submitting = true);
    try {
      final result = await onRate(
        AspectRating(
          wifi: _wifi,
          power: _power,
          comfort: _comfort,
          price: _price,
        ),
      );
      if (!mounted) return;
      setState(() {
        _summary = result.summary;
        _myRating = result.myRating;
        _submitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasExisting
                ? 'Rating berhasil diperbarui.'
                : 'Rating berhasil disimpan.',
          ),
        ),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _showReportDialog() async {
    final onReport = widget.onReport;
    if (onReport == null) return;

    const presets = [
      'Tempat sudah tutup permanen',
      'Alamat atau titik peta tidak sesuai',
      'Informasi fasilitas tidak akurat',
      'Foto atau konten tidak pantas',
    ];
    String? selectedReason = presets.first;
    final customController = TextEditingController();
    var sending = false;

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Laporkan spot'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Pilih alasan laporan agar data direktori tetap akurat:',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                    const SizedBox(height: 10),
                    for (final option in presets)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: ChoiceChip(
                          label: Text(option),
                          selected: selectedReason == option,
                          onSelected: sending
                              ? null
                              : (_) => setDialogState(
                                  () => selectedReason = option,
                                ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: customController,
                      enabled: !sending,
                      maxLength: 200,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Detail tambahan (opsional)',
                        hintText: 'Tulis alasan lain jika perlu',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: sending
                      ? null
                      : () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: sending
                      ? null
                      : () async {
                          final extra = customController.text.trim();
                          final reason = extra.isNotEmpty
                              ? '${selectedReason ?? 'Laporan'}: $extra'
                              : (selectedReason ?? '');
                          if (reason.trim().length < 3) return;
                          setDialogState(() => sending = true);
                          try {
                            await onReport(reason);
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop(true);
                            }
                          } on Exception catch (error) {
                            setDialogState(() => sending = false);
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(content: Text(error.toString())),
                              );
                            }
                          }
                        },
                  child: sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Kirim laporan'),
                ),
              ],
            );
          },
        );
      },
    );
    customController.dispose();

    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Terima kasih, laporan sudah dikirim.')),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus rekomendasi?'),
        content: Text(
          '“${widget.spot.name}” akan dihapus secara permanen dari direktori.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final spot = widget.spot;
    final openStatus = parseOpenStatus(spot.hours);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail spot'),
        actions: [
          if (widget.onToggleFavorite != null)
            IconButton(
              onPressed: _handleToggleFavorite,
              tooltip: _isFavorite ? 'Hapus dari favorit' : 'Simpan ke favorit',
              icon: Icon(
                _isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _isFavorite ? _favoriteColor : AppColors.muted,
              ),
            ),
          if (!spot.isOwn && widget.onReport != null)
            IconButton(
              onPressed: _showReportDialog,
              tooltip: 'Laporkan spot',
              icon: const Icon(Icons.flag_outlined, color: AppColors.muted),
            ),
          if (spot.isOwn)
            IconButton(
              onPressed: () => _confirmDelete(context),
              tooltip: 'Hapus rekomendasi',
              icon: Icon(
                Icons.delete_outline_rounded,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: PageWidth(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              AspectRatio(aspectRatio: 1.75, child: SpotCover(spot: spot)),
              Padding(
                padding: const EdgeInsets.fromLTRB(pageInset, 20, pageInset, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.added) ...[
                      const InfoNote(
                        text: 'Rekomendasi berhasil disimpan ke direktori.',
                        icon: Icons.check_circle_outline_rounded,
                      ),
                      const SizedBox(height: 15),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        SpotTypeBadge(spotType: spot.spotType),
                        if (openStatus != null)
                          _OpenStatusBadge(status: openStatus),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      spot.name,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        height: 1.14,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      _contributorLabel(spot),
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                    if (widget.onToggleVisited != null) ...[
                      const SizedBox(height: 15),
                      _VisitStatusCard(
                        isVisited: _isVisited,
                        visitedAt: _visitedAt,
                        loading: _togglingVisit,
                        onToggle: _handleToggleVisited,
                      ),
                    ],
                    const SizedBox(height: 17),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final textScale =
                            MediaQuery.textScalerOf(context).scale(14) / 14;
                        final itemWidth = width / textScale < 310
                            ? width
                            : (width - 10) / 2;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            SizedBox(
                              width: itemWidth,
                              child: _Fact(
                                icon: Icons.payments_outlined,
                                title: 'Estimasi harga',
                                value: spot.price.description,
                              ),
                            ),
                            SizedBox(
                              width: itemWidth,
                              child: _Fact(
                                icon: Icons.schedule_rounded,
                                title: 'Jam operasional',
                                value: spot.hours.isEmpty
                                    ? 'Belum dicantumkan'
                                    : spot.hours,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    const Text('Lokasi', style: sectionTitle),
                    const SizedBox(height: 7),
                    Text(
                      spot.address,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    if (spot.hasCoordinates) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Koordinat: ${spot.lat!.toStringAsFixed(5)}, '
                        '${spot.lng!.toStringAsFixed(5)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 165,
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.line),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: IgnorePointer(
                            child: FlutterMap(
                              options: MapOptions(
                                initialCenter: LatLng(spot.lat!, spot.lng!),
                                initialZoom: 16,
                                interactionOptions: const InteractionOptions(
                                  flags: InteractiveFlag.none,
                                ),
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName:
                                      'id.titiknugas.titik_nugas',
                                ),
                                MarkerLayer(
                                  markers: [
                                    Marker(
                                      point: LatLng(spot.lat!, spot.lng!),
                                      width: 42,
                                      height: 42,
                                      child: const Icon(
                                        Icons.location_pin,
                                        color: AppColors.blue,
                                        size: 40,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _openGoogleMaps,
                          icon: const Icon(Icons.directions_outlined),
                          label: const Text('Buka di Google Maps'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    const Text('Fasilitas utama', style: sectionTitle),
                    const SizedBox(height: 8),
                    if (spot.facilities.isEmpty)
                      const Text(
                        'Belum dicantumkan.',
                        style: TextStyle(color: AppColors.muted),
                      )
                    else
                      FacilityTags(facilities: spot.facilities),
                    const SizedBox(height: 18),
                    const Text('Catatan suasana belajar', style: sectionTitle),
                    const SizedBox(height: 7),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: AppColors.line),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        spot.note.isEmpty ? 'Belum ada catatan.' : spot.note,
                        style: const TextStyle(
                          color: AppColors.muted,
                          height: 1.45,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text('Rating mahasiswa', style: sectionTitle),
                    const SizedBox(height: 8),
                    _RatingSummaryCard(summary: _summary),
                    if (widget.onRate != null) ...[
                      const SizedBox(height: 14),
                      _RateSpotCard(
                        hasExistingRating: _myRating != null,
                        wifi: _wifi,
                        power: _power,
                        comfort: _comfort,
                        price: _price,
                        submitting: _submitting,
                        canSubmit: _canSubmit,
                        onWifiChanged: (v) => setState(() => _wifi = v),
                        onPowerChanged: (v) => setState(() => _power = v),
                        onComfortChanged: (v) => setState(() => _comfort = v),
                        onPriceChanged: (v) => setState(() => _price = v),
                        onSubmit: _submitRating,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _contributorLabel(Spot spot) {
    if (!spot.isOwn) {
      return spot.contributor.isEmpty
          ? 'Dari kontributor'
          : 'Dari ${spot.contributor}';
    }
    if (spot.contributor.isEmpty) return 'Rekomendasi kamu';
    return 'Ditambahkan oleh ${spot.contributor}';
  }
}

class _VisitStatusCard extends StatelessWidget {
  const _VisitStatusCard({
    required this.isVisited,
    required this.visitedAt,
    required this.loading,
    required this.onToggle,
  });

  final bool isVisited;
  final DateTime? visitedAt;
  final bool loading;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final bg = isVisited ? const Color(0xFFF0FDF4) : Colors.white;
    final borderColor = isVisited ? const Color(0xFFBBF7D0) : AppColors.line;
    final accent = isVisited ? const Color(0xFF15803D) : AppColors.muted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            isVisited
                ? Icons.check_circle_rounded
                : Icons.check_circle_outline_rounded,
            color: accent,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isVisited ? 'Sudah dikunjungi' : 'Belum dikunjungi',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isVisited ? const Color(0xFF15803D) : AppColors.ink,
                  ),
                ),
                if (isVisited && visitedAt != null)
                  Text(
                    'Dicatat ${formatIndonesianDate(visitedAt!)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : isVisited
              ? TextButton(
                  onPressed: onToggle,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.muted,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('Batalkan'),
                )
              : FilledButton.tonal(
                  onPressed: onToggle,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('Tandai sudah'),
                ),
        ],
      ),
    );
  }
}

class _OpenStatusBadge extends StatelessWidget {
  const _OpenStatusBadge({required this.status});

  final OpenStatus status;

  @override
  Widget build(BuildContext context) {
    final bg = status.isOpen
        ? const Color(0xFFDCFCE7)
        : const Color(0xFFE2E8F0);
    final fg = status.isOpen
        ? const Color(0xFF15803D)
        : const Color(0xFF475569);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              status.isOpen ? Icons.circle : Icons.schedule_rounded,
              size: status.isOpen ? 8 : 13,
              color: fg,
            ),
            const SizedBox(width: 6),
            Text(
              status.label,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingSummaryCard extends StatelessWidget {
  const _RatingSummaryCard({required this.summary});

  final RatingSummary summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: !summary.hasRatings
          ? const Row(
              children: [
                Icon(Icons.star_outline_rounded, color: AppColors.muted),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Belum ada rating. Jadilah yang pertama menilai tempat ini.',
                    style: TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(Icons.star_rounded, color: _starColor, size: 30),
                    const SizedBox(width: 6),
                    Text(
                      RatingSummary.formatScore(summary.overall!),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'dari ${summary.count} penilai',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppColors.line),
                const SizedBox(height: 12),
                _AspectScoreBar(label: 'Wi-Fi', score: summary.wifi),
                const SizedBox(height: 8),
                _AspectScoreBar(label: 'Colokan', score: summary.power),
                const SizedBox(height: 8),
                _AspectScoreBar(label: 'Kenyamanan', score: summary.comfort),
                const SizedBox(height: 8),
                _AspectScoreBar(label: 'Harga', score: summary.price),
              ],
            ),
    );
  }
}

class _AspectScoreBar extends StatelessWidget {
  const _AspectScoreBar({required this.label, required this.score});

  final String label;
  final double? score;

  @override
  Widget build(BuildContext context) {
    final value = (score ?? 0).clamp(0.0, 5.0);
    return Row(
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: value / 5.0,
              minHeight: 7,
              backgroundColor: AppColors.paleBlue,
              valueColor: const AlwaysStoppedAnimation<Color>(_starColor),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 30,
          child: Text(
            score == null ? '-' : RatingSummary.formatScore(score!),
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _RateSpotCard extends StatelessWidget {
  const _RateSpotCard({
    required this.hasExistingRating,
    required this.wifi,
    required this.power,
    required this.comfort,
    required this.price,
    required this.submitting,
    required this.canSubmit,
    required this.onWifiChanged,
    required this.onPowerChanged,
    required this.onComfortChanged,
    required this.onPriceChanged,
    required this.onSubmit,
  });

  final bool hasExistingRating;
  final int wifi;
  final int power;
  final int comfort;
  final int price;
  final bool submitting;
  final bool canSubmit;
  final ValueChanged<int> onWifiChanged;
  final ValueChanged<int> onPowerChanged;
  final ValueChanged<int> onComfortChanged;
  final ValueChanged<int> onPriceChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            hasExistingRating ? 'Rating kamu' : 'Beri rating tempat ini',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih 1–5 bintang untuk keempat aspek di bawah.',
            style: TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          _StarInputRow(
            label: 'Wi-Fi',
            value: wifi,
            enabled: !submitting,
            onChanged: onWifiChanged,
          ),
          _StarInputRow(
            label: 'Colokan',
            value: power,
            enabled: !submitting,
            onChanged: onPowerChanged,
          ),
          _StarInputRow(
            label: 'Kenyamanan',
            value: comfort,
            enabled: !submitting,
            onChanged: onComfortChanged,
          ),
          _StarInputRow(
            label: 'Harga',
            value: price,
            enabled: !submitting,
            onChanged: onPriceChanged,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: canSubmit ? onSubmit : null,
            child: submitting
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : Text(hasExistingRating ? 'Perbarui rating' : 'Kirim rating'),
          ),
        ],
      ),
    );
  }
}

class _StarInputRow extends StatelessWidget {
  const _StarInputRow({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final int value;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        for (var star = 1; star <= 5; star++)
          IconButton(
            onPressed: enabled ? () => onChanged(star) : null,
            tooltip: '$label $star bintang',
            padding: const EdgeInsets.symmetric(horizontal: 2),
            constraints: const BoxConstraints(minWidth: 34, minHeight: 36),
            visualDensity: VisualDensity.compact,
            icon: Icon(
              star <= value ? Icons.star_rounded : Icons.star_outline_rounded,
              color: star <= value ? _starColor : AppColors.muted,
              size: 26,
            ),
          ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.blue, size: 20),
          const SizedBox(height: 7),
          Text(
            title,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
