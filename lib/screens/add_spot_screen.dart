import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show Uint8List, listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../spot.dart';
import '../widgets/ui.dart';
import 'pick_location_screen.dart';

class NewSpotInput {
  const NewSpotInput({
    required this.name,
    required this.address,
    required this.price,
    required this.spotType,
    required this.lat,
    required this.lng,
    required this.hours,
    required this.facilities,
    required this.note,
    required this.photoBytes,
    this.isAnonymous = false,
  });

  final String name;
  final String address;
  final Price price;
  final SpotType spotType;
  final double lat;
  final double lng;
  final String hours;
  final List<String> facilities;
  final String note;
  final Uint8List photoBytes;
  final bool isAnonymous;
}

class AddSpotScreen extends StatefulWidget {
  const AddSpotScreen({super.key, required this.onSubmit});

  final Future<Spot> Function(NewSpotInput input) onSubmit;

  @override
  State<AddSpotScreen> createState() => _AddSpotScreenState();
}

class _AddSpotScreenState extends State<AddSpotScreen> {
  static const _maxPhotoBytes = 5 * 1024 * 1024;

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _hours = TextEditingController();
  final _facilities = TextEditingController();
  final _note = TextEditingController();
  Price? _price;
  SpotType? _spotType;
  final _location = GlobalKey<FormFieldState<LatLng>>();
  final _cover = GlobalKey<FormFieldState<Uint8List>>();
  String? _photoError;
  bool _pickingPhoto = false;
  bool _submitting = false;
  bool _isAnonymous = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _hours.dispose();
    _facilities.dispose();
    _note.dispose();
    super.dispose();
  }

  bool _isJpegOrPng(Uint8List bytes) {
    const pngHeader = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < pngHeader.length) return false;
    final isJpeg = bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255;
    final isPng = listEquals(bytes.sublist(0, pngHeader.length), pngHeader);
    return isJpeg || isPng;
  }

  Future<void> _pickPhoto(
    FormFieldState<Uint8List> field,
    ImageSource source,
  ) async {
    setState(() {
      _pickingPhoto = true;
      _photoError = null;
    });
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      if (await file.length() > _maxPhotoBytes) {
        if (mounted) setState(() => _photoError = 'Ukuran foto maksimal 5 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!_isJpegOrPng(bytes)) {
        if (mounted) setState(() => _photoError = 'Pilih foto JPG atau PNG.');
        return;
      }
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 920);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      if (!mounted) return;
      field.didChange(bytes);
    } on PlatformException {
      if (mounted) {
        setState(
          () => _photoError = source == ImageSource.camera
              ? 'Kamera belum bisa dibuka. Periksa izin kamera.'
              : 'Galeri belum bisa dibuka. Coba lagi.',
        );
      }
    } on Exception {
      if (mounted) {
        setState(() => _photoError = 'Foto gagal dibaca. Pilih foto lain.');
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  String? _required(String? value) {
    return (value ?? '').trim().isEmpty ? 'Kolom ini wajib diisi.' : null;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(
        invalid.first.context,
        alignment: 0.12,
        duration: const Duration(milliseconds: 220),
      );
      return;
    }

    final facilities = _facilities.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList(growable: false);
    final point = _location.currentState!.value!;
    final photoBytes = _cover.currentState!.value!;

    setState(() => _submitting = true);
    try {
      final created = await widget.onSubmit(
        NewSpotInput(
          name: _name.text.trim(),
          address: _address.text.trim(),
          price: _price!,
          spotType: _spotType!,
          lat: point.latitude,
          lng: point.longitude,
          hours: _hours.text.trim(),
          facilities: facilities,
          note: _note.text.trim(),
          photoBytes: photoBytes,
          isAnonymous: _isAnonymous,
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah rekomendasi')),
      body: SafeArea(
        top: false,
        child: PageWidth(
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(pageInset, 19, pageInset, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const InfoNote(
                    text:
                        'Rekomendasi dan foto akan disimpan ke server agar tampil untuk semua pengguna.',
                  ),
                  const SizedBox(height: 19),
                  TextFormField(
                    controller: _name,
                    validator: _required,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama tempat / kafe *',
                      hintText: 'Contoh: Kopi Sela Kampus',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _address,
                    validator: _required,
                    maxLength: 180,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Alamat / patokan lokasi *',
                      hintText: 'Contoh: Jalan Selatan Kampus',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('Titik koordinat lokasi *', style: sectionTitle),
                  const SizedBox(height: 8),
                  FormField<LatLng>(
                    key: _location,
                    validator: (value) =>
                        value == null ? 'Pilih titik koordinat di peta.' : null,
                    builder: (field) {
                      final point = field.value;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: field.hasError
                                    ? Theme.of(context).colorScheme.error
                                    : AppColors.line,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  point == null
                                      ? Icons.add_location_alt_outlined
                                      : Icons.location_on_rounded,
                                  color: point == null
                                      ? AppColors.muted
                                      : AppColors.blue,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    point == null
                                        ? 'Belum ada titik dipilih'
                                        : '${point.latitude.toStringAsFixed(5)}, '
                                              '${point.longitude.toStringAsFixed(5)}',
                                    style: TextStyle(
                                      color: point == null
                                          ? AppColors.muted
                                          : AppColors.ink,
                                      fontWeight: point == null
                                          ? FontWeight.w400
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () async {
                                    FocusScope.of(context).unfocus();
                                    final picked = await Navigator.of(context)
                                        .push<LatLng>(
                                          MaterialPageRoute(
                                            builder: (_) => PickLocationScreen(
                                              initialLat: point?.latitude,
                                              initialLng: point?.longitude,
                                            ),
                                          ),
                                        );
                                    if (!mounted || picked == null) return;
                                    field.didChange(picked);
                                  },
                                  child: Text(
                                    point == null ? 'Pilih di peta' : 'Ubah',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (field.hasError) ...[
                            const SizedBox(height: 6),
                            Text(
                              field.errorText!,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<SpotType>(
                    initialValue: _spotType,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Kategori tempat *',
                    ),
                    items: [
                      for (final type in SpotType.values)
                        DropdownMenuItem(
                          value: type,
                          child: Text(
                            '${type.label} · ${type.description}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => _spotType = value,
                    validator: (value) =>
                        value == null ? 'Pilih kategori tempat.' : null,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<Price>(
                    initialValue: _price,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Rentang harga *',
                    ),
                    items: [
                      for (final price in Price.values)
                        DropdownMenuItem(
                          value: price,
                          child: Text('${price.label} (${price.shortLabel})'),
                        ),
                    ],
                    onChanged: (value) => _price = value,
                    validator: (value) =>
                        value == null ? 'Pilih rentang harga.' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _hours,
                    maxLength: 70,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Jam operasional',
                      hintText: 'Contoh: 09.00–22.00',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _facilities,
                    maxLength: 220,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Fasilitas tersedia',
                      hintText: 'Contoh: Wi-Fi, Colokan, AC',
                      helperText: 'Pisahkan fasilitas dengan koma.',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('Foto sampul *', style: sectionTitle),
                  const SizedBox(height: 8),
                  FormField<Uint8List>(
                    key: _cover,
                    validator: (value) =>
                        value == null ? 'Pilih foto sampul.' : null,
                    builder: (field) {
                      final photo = field.value;
                      final error = _photoError ?? field.errorText;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (photo != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.memory(
                                photo,
                                height: 152,
                                fit: BoxFit.cover,
                                cacheWidth: 840,
                                semanticLabel: 'Pratinjau foto sampul',
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: (_pickingPhoto || _submitting)
                                      ? null
                                      : () => _pickPhoto(
                                          field,
                                          ImageSource.gallery,
                                        ),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                  ),
                                  label: Text(
                                    photo == null ? 'Galeri' : 'Ganti galeri',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: (_pickingPhoto || _submitting)
                                      ? null
                                      : () => _pickPhoto(
                                          field,
                                          ImageSource.camera,
                                        ),
                                  icon: const Icon(Icons.photo_camera_outlined),
                                  label: const Text('Kamera'),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            error ?? 'JPG atau PNG, maksimal 5 MB',
                            style: TextStyle(
                              fontSize: 12,
                              color: error == null
                                  ? AppColors.muted
                                  : Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _note,
                    maxLength: 500,
                    minLines: 3,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Catatan suasana belajar',
                      hintText:
                          'Ceritakan suasana, kenyamanan, atau tips memilih tempat duduk.',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: SwitchListTile(
                      value: _isAnonymous,
                      onChanged: _submitting
                          ? null
                          : (value) => setState(() => _isAnonymous = value),
                      title: const Text(
                        'Kirim sebagai Anonim',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Sembunyikan nama profilmu pada rekomendasi ini.',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: (_pickingPhoto || _submitting) ? null : _submit,
                    child: _submitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.4,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Simpan rekomendasi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
