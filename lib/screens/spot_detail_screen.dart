import 'package:flutter/material.dart';

import '../spot.dart';
import '../widgets/ui.dart';

const _starColor = Color(0xFFF59E0B);

class SpotDetailScreen extends StatefulWidget {
  const SpotDetailScreen({
    super.key,
    required this.spot,
    this.added = false,
    this.onRate,
  });

  final Spot spot;
  final bool added;
  final Future<RatingUpdateResult> Function(AspectRating rating)? onRate;

  @override
  State<SpotDetailScreen> createState() => _SpotDetailScreenState();
}

class _SpotDetailScreenState extends State<SpotDetailScreen> {
  late RatingSummary _summary = widget.spot.ratingSummary;
  late AspectRating? _myRating = widget.spot.myRating;

  late int _wifi = widget.spot.myRating?.wifi ?? 0;
  late int _power = widget.spot.myRating?.power ?? 0;
  late int _comfort = widget.spot.myRating?.comfort ?? 0;
  late int _price = widget.spot.myRating?.price ?? 0;
  bool _submitting = false;

  bool get _canSubmit =>
      !_submitting && _wifi > 0 && _power > 0 && _comfort > 0 && _price > 0;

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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail spot'),
        actions: [
          if (spot.isOwn)
            IconButton(
              onPressed: () => _confirmDelete(context),
              tooltip: 'Hapus rekomendasi',
              icon: Icon(
                Icons.delete_outline_rounded,
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          if (spot.isOwn) const SizedBox(width: 6),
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
