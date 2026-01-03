import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/models/property.dart';
import 'package:mapsreimagined/theme.dart';

class MapViewPage extends StatefulWidget {
  const MapViewPage({super.key});
  @override
  State<MapViewPage> createState() => _MapViewPageState();
}

class _MapViewPageState extends State<MapViewPage> {
  final _repo = InMemoryInspectionRepository();
  List<PropertyModel> _properties = [];
  bool _loading = true;
  late final MapController _mapController = MapController();
  StreamSubscription<List<PropertyModel>>? _sub;

  @override
  void initState() {
    super.initState();
    _load();
    _sub = _repo.watchProperties().listen((props) {
      if (!mounted) return;
      setState(() => _properties = props);
    }, onError: (e) => debugPrint('watchProperties error: $e'));
  }

  Future<void> _load() async {
    final props = await _repo.listProperties();
    if (!mounted) return;
    setState(() {
      _properties = props;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Map View'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.pop()),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _buildFlutterMap(colors),
              ),
            ),
    );
  }

  Widget _buildFlutterMap(ColorScheme colors) {
    final propsWithLoc = _properties.where((p) => p.lat != null && p.lng != null).toList();
    final center = propsWithLoc.isNotEmpty
        ? ll.LatLng(propsWithLoc.map((p) => p.lat!).reduce((a, b) => a + b) / propsWithLoc.length, propsWithLoc.map((p) => p.lng!).reduce((a, b) => a + b) / propsWithLoc.length)
        : const ll.LatLng(40.758, -73.9855);
    return Stack(children: [
      FlutterMap(
        mapController: _mapController,
        options: MapOptions(initialCenter: center, initialZoom: 12, interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate)),
        children: [
          TileLayer(urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', subdomains: const ['a', 'b', 'c']),
          MarkerLayer(markers: [
            for (final p in propsWithLoc)
              Marker(
                point: ll.LatLng(p.lat!, p.lng!),
                width: 60,
                height: 60,
                child: _Marker(property: p, onTap: () => _showPropertySheet(p)),
              )
          ]),
        ],
      ),
      Positioned(
        right: 12,
        bottom: 12,
        child: FloatingActionButton.small(
          heroTag: 'fit_all',
          onPressed: () => _fitAll(propsWithLoc, fallback: center),
          child: const Icon(Icons.center_focus_strong),
        ),
      )
    ]);
  }

  void _fitAll(List<PropertyModel> propsWithLoc, {required ll.LatLng fallback}) {
    if (propsWithLoc.isEmpty) {
      _mapController.move(fallback, 12);
      return;
    }
    final avgLat = propsWithLoc.map((p) => p.lat!).reduce((a, b) => a + b) / propsWithLoc.length;
    final avgLng = propsWithLoc.map((p) => p.lng!).reduce((a, b) => a + b) / propsWithLoc.length;
    // Rough zoom heuristic: spread influences zoom
    final lats = propsWithLoc.map((p) => p.lat!).toList()..sort();
    final lngs = propsWithLoc.map((p) => p.lng!).toList()..sort();
    final spread = ((lats.last - lats.first).abs() + (lngs.last - lngs.first).abs());
    final zoom = spread > 60
        ? 2.5
        : spread > 20
            ? 4.5
            : spread > 5
                ? 7.5
                : spread > 1
                    ? 10.5
                    : 12.0;
    _mapController.move(ll.LatLng(avgLat, avgLng), zoom);
  }

  void _showPropertySheet(PropertyModel p) {
    final colors = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      isScrollControlled: false,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.place),
            const SizedBox(width: 8),
            Expanded(child: Text(p.name, style: Theme.of(context).textTheme.titleLarge)),
          ]),
          const SizedBox(height: 8),
          Text(p.address, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  context.push('/property/${p.id}');
                },
                icon: const Icon(Icons.info_outline),
                label: const Text('Details'),
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              onPressed: () {
                Navigator.of(context).pop();
                if (p.lat != null && p.lng != null) {
                  _mapController.move(ll.LatLng(p.lat!, p.lng!), 15);
                }
              },
              icon: const Icon(Icons.my_location),
              tooltip: 'Center here',
            )
          ])
        ]),
      ),
    );
  }
}

class _Marker extends StatelessWidget {
  final PropertyModel property;
  final VoidCallback onTap;
  const _Marker({required this.property, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final score = property.riskScore;
    final ring = score >= 66 ? Colors.red : score >= 33 ? Colors.orange : Colors.green;
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: ring, width: 3),
            color: colors.primary,
          ),
          alignment: Alignment.center,
          child: Text(property.name.substring(0, 1), style: Theme.of(context).textTheme.labelMedium!.withColor(colors.onPrimary)),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: colors.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: colors.outline.withValues(alpha: 0.2))),
          child: Text(property.name, style: Theme.of(context).textTheme.labelMedium),
        )
      ]),
    );
  }
}
