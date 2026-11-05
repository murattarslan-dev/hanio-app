import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../theme/app_theme.dart';

const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _fallback = LatLng(39.925533, 32.866287); // Ankara (Turkiye merkezi)

/// Haritadan konum secmek icin dialog acar. Secilen konumu dondurur (iptalde null).
Future<LatLng?> showLocationPicker(BuildContext context, {LatLng? initial}) {
  return showDialog<LatLng>(
    context: context,
    builder: (_) => _LocationPickerDialog(initial: initial),
  );
}

/// Form icinde konum alani: mevcut lat/lng gosterir, "Haritadan sec" ile secer.
class LocationPickerField extends StatelessWidget {
  const LocationPickerField({
    super.key,
    required this.lat,
    required this.lng,
    required this.onChanged,
    this.label = 'Konum',
    this.enabled = true,
  });

  final double? lat;
  final double? lng;
  final void Function(double? lat, double? lng) onChanged;
  final String label;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final has = lat != null && lng != null;
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      child: Row(
        children: [
          Icon(Icons.place_outlined,
              color: has ? scheme.primary : scheme.outline, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              has
                  ? '${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}'
                  : 'Seçilmedi',
              style: TextStyle(color: has ? null : scheme.outline),
            ),
          ),
          if (has && enabled)
            IconButton(
              tooltip: 'Kaldır',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () => onChanged(null, null),
            ),
          TextButton.icon(
            onPressed: enabled
                ? () async {
                    final picked = await showLocationPicker(
                      context,
                      initial: has ? LatLng(lat!, lng!) : null,
                    );
                    if (picked != null) {
                      onChanged(picked.latitude, picked.longitude);
                    }
                  }
                : null,
            icon: const Icon(Icons.map_outlined, size: 18),
            label: Text(has ? 'Değiştir' : 'Haritadan seç'),
          ),
        ],
      ),
    );
  }
}

/// Detay ekranlarinda konum onizlemesi (kucuk, etkilesimsiz harita).
class LocationPreview extends StatelessWidget {
  const LocationPreview(
      {super.key, required this.lat, required this.lng, this.height = 160});

  final double lat;
  final double lng;
  final double height;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(lat, lng);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          options: MapOptions(
            initialCenter: point,
            initialZoom: 15,
            interactionOptions:
                const InteractionOptions(flags: InteractiveFlag.none),
          ),
          children: [
            TileLayer(
                urlTemplate: _tileUrl,
                userAgentPackageName: 'com.murattarslan.hanio'),
            MarkerLayer(markers: [
              Marker(
                point: point,
                width: 40,
                height: 40,
                child: Icon(Icons.location_on,
                    color: context.palette.danger, size: 36),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _LocationPickerDialog extends StatefulWidget {
  const _LocationPickerDialog({this.initial});
  final LatLng? initial;

  @override
  State<_LocationPickerDialog> createState() => _LocationPickerDialogState();
}

class _LocationPickerDialogState extends State<_LocationPickerDialog> {
  final _map = MapController();
  late LatLng _selected;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initial ?? _fallback;
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _snack('Konum servisi kapalı');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        _snack('Konum izni verilmedi');
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final here = LatLng(pos.latitude, pos.longitude);
      setState(() => _selected = here);
      _map.move(here, 16);
    } catch (e) {
      _snack('Konum alınamadı');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: size.width < 640 ? size.width - 32 : 560,
        height: size.height < 640 ? size.height - 120 : 520,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(children: [
                Expanded(
                    child: Text('Konum seç',
                        style: Theme.of(context).textTheme.titleLarge)),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context)),
              ]),
            ),
            Expanded(
              child: Stack(children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: _selected,
                    initialZoom: widget.initial != null ? 15 : 6,
                    onTap: (_, p) => setState(() => _selected = p),
                  ),
                  children: [
                    TileLayer(
                        urlTemplate: _tileUrl,
                        userAgentPackageName: 'com.murattarslan.hanio'),
                    MarkerLayer(markers: [
                      Marker(
                        point: _selected,
                        width: 44,
                        height: 44,
                        child: Icon(Icons.location_on,
                            color: context.palette.danger, size: 40),
                      ),
                    ]),
                  ],
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'loc-me',
                    onPressed: _locating ? null : _useMyLocation,
                    child: _locating
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${_selected.latitude.toStringAsFixed(5)}, ${_selected.longitude.toStringAsFixed(5)}',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.outline),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, _selected),
                  icon: const Icon(Icons.check),
                  label: const Text('Seç'),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
