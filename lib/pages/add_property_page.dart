import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mapsreimagined/data/repository.dart';
import 'package:mapsreimagined/widgets/map_picker.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:mapsreimagined/widgets/gradient_button.dart';
import 'package:mapsreimagined/services/geocoding_service.dart';
import 'dart:async';

class AddPropertyPage extends StatefulWidget {
  const AddPropertyPage({super.key});
  @override
  State<AddPropertyPage> createState() => _AddPropertyPageState();
}

class _AddPropertyPageState extends State<AddPropertyPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _addrFocus = FocusNode();
  bool _saving = false;
  final _repo = InMemoryInspectionRepository();
  double? _lat;
  double? _lng;
  bool _showMap = true;
  final _geo = GeocodingService();
  Timer? _debounce;
  List<AddressSuggestion> _suggestions = const [];
  bool _searching = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addrCtrl.dispose();
    _addrFocus.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _addrCtrl.addListener(_onAddrChanged);
  }

  void _onAddrChanged() {
    _debounce?.cancel();
    final query = _addrCtrl.text;
    if (!_addrFocus.hasFocus || query.trim().length < 3) {
      setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => _searching = true);
      final res = await _geo.search(query);
      if (!mounted) return;
      setState(() {
        _suggestions = res;
        _searching = false;
      });
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final p = await _repo.createProperty(
        name: _nameCtrl.text.trim(),
        address: _addrCtrl.text.trim(),
        lat: _lat,
        lng: _lng,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Property created successfully!')));
      context.go('/');
    } catch (e) {
      debugPrint('createProperty failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to save: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Property'),
        leading: IconButton(icon: const Icon(Icons.close), color: colors.primary, onPressed: () => context.pop()),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.asset('assets/images/modern_apartment_exterior_blue_1767350545741.jpg', height: 160, width: double.infinity, fit: BoxFit.cover)),
                  const SizedBox(height: 12),
                  Text('Create a new property to inspect', style: text.titleLarge),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Property name', prefixIcon: Icon(Icons.home)),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addrCtrl,
                    focusNode: _addrFocus,
                    decoration: InputDecoration(
                      labelText: 'Address',
                      prefixIcon: const Icon(Icons.location_on),
                      suffixIcon: _searching ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))) : null,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter an address' : null,
                  ),
                  if (_suggestions.isNotEmpty && _addrFocus.hasFocus) ...[
                    const SizedBox(height: 6),
                    Container(
                      decoration: BoxDecoration(border: Border.all(color: colors.outline.withValues(alpha: 0.2)), borderRadius: BorderRadius.circular(12), color: colors.surface),
                      child: Column(children: [
                        for (final s in _suggestions)
                          ListTile(
                            dense: true,
                            leading: Icon(Icons.place, color: colors.primary),
                            title: Text(s.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () {
                              setState(() {
                                _addrCtrl.text = s.displayName;
                                _lat = s.lat;
                                _lng = s.lng;
                                _suggestions = const [];
                              });
                            },
                          )
                      ]),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(children: [
                    Icon(Icons.map, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Pin location on map (optional)', style: text.labelLarge)),
                    Switch(
                      value: _showMap,
                      onChanged: (v) => setState(() => _showMap = v),
                    )
                  ]),
                  const SizedBox(height: 8),
                  if (_showMap)
                    SizedBox(
                      height: 240,
                      child: MapPicker(
                        initialCenter: const ll.LatLng(40.758, -73.9855),
                        value: _lat != null && _lng != null ? ll.LatLng(_lat!, _lng!) : null,
                        onChanged: (ll.LatLng pos) {
                          setState(() {
                            _lat = pos.latitude;
                            _lng = pos.longitude;
                          });
                          // Reverse geocode and push into address field
                          _geo.reverseGeocode(lat: pos.latitude, lng: pos.longitude).then((addr) {
                            if (!mounted || addr == null) return;
                            // Only overwrite if user isn't actively typing
                            if (!_addrFocus.hasFocus) {
                              setState(() => _addrCtrl.text = addr);
                            }
                          });
                        },
                      ),
                    ),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerRight,
                    child: GradientButton(label: _saving ? 'Saving...' : 'Create', icon: Icons.add, onPressed: _saving ? null : _save),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
