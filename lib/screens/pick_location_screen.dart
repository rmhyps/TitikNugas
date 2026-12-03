import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../services/location_service.dart';
import '../widgets/ui.dart';

class PickLocationScreen extends StatefulWidget {
  const PickLocationScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.locationService = const LocationService(),
  });

  final double? initialLat;
  final double? initialLng;
  final LocationService locationService;

  @override
  State<PickLocationScreen> createState() => _PickLocationScreenState();
}

class _PickLocationScreenState extends State<PickLocationScreen> {
  final _mapController = MapController();
  late LatLng _selected = LatLng(
    widget.initialLat ?? LocationService.defaultLat,
    widget.initialLng ?? LocationService.defaultLng,
  );
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialLat == null || widget.initialLng == null) {
      _goToMyLocation(silentOnError: true);
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _goToMyLocation({bool silentOnError = false}) async {
    setState(() => _locating = true);
    final result = await widget.locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() => _locating = false);

    if (result.hasCoordinates) {
      final point = LatLng(result.lat!, result.lng!);
      setState(() => _selected = point);
      _mapController.move(point, 16.5);
      return;
    }

    if (!silentOnError && result.message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih titik lokasi')),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _selected,
              initialZoom: 16,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture) {
                  setState(() => _selected = camera.center);
                }
              },
              onTap: (_, point) {
                setState(() => _selected = point);
                _mapController.move(point, _mapController.camera.zoom);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'id.titiknugas.titik_nugas',
              ),
            ],
          ),
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 34),
                child: Icon(
                  Icons.location_pin,
                  size: 46,
                  color: AppColors.blue,
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 184,
            child: FloatingActionButton.small(
              heroTag: 'my-location-fab',
              tooltip: 'Arahkan ke lokasi saya',
              backgroundColor: Colors.white,
              foregroundColor: AppColors.blue,
              onPressed: _locating ? null : () => _goToMyLocation(),
              child: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1416223B),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Geser peta atau ketuk titik untuk mengarahkan pin',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Koordinat: ${_selected.latitude.toStringAsFixed(5)}, '
                      '${_selected.longitude.toStringAsFixed(5)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(_selected),
                      child: const Text('Gunakan titik ini'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
