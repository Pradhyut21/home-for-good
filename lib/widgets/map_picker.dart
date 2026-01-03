import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as ll;

/// A reusable map picker using flutter_map + OSM tiles.
/// Tapping the map sets a marker and reports the selected coordinate.
class MapPicker extends StatefulWidget {
  final ll.LatLng initialCenter;
  final double initialZoom;
  final ll.LatLng? value;
  final ValueChanged<ll.LatLng> onChanged;
  const MapPicker({super.key, required this.initialCenter, required this.onChanged, this.value, this.initialZoom = 13});

  @override
  State<MapPicker> createState() => _MapPickerState();
}

class _MapPickerState extends State<MapPicker> {
  late ll.LatLng? _selected = widget.value;

  @override
  void didUpdateWidget(covariant MapPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If parent updates the selected value, reflect it on the map marker
    if (widget.value != oldWidget.value) {
      setState(() => _selected = widget.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: widget.value ?? widget.initialCenter,
            initialZoom: widget.initialZoom,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onTap: (tapPos, latLng) {
              setState(() => _selected = latLng);
              widget.onChanged(latLng);
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
              subdomains: const ['a', 'b', 'c'],
              userAgentPackageName: 'com.example.mapsreimagined',
            ),
            if (_selected != null)
              MarkerLayer(markers: [
                Marker(
                  point: _selected!,
                  width: 36,
                  height: 36,
                  child: Icon(Icons.location_pin, color: colors.error, size: 36),
                ),
              ]),
          ],
        ),
        Positioned(
          right: 8,
          top: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
            child: Text(_selected == null ? 'Tap to select a location' : 'Selected: ${_selected!.latitude.toStringAsFixed(5)}, ${_selected!.longitude.toStringAsFixed(5)}'),
          ),
        )
      ]),
    );
  }
}
