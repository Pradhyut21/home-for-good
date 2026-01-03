import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AddressSuggestion {
  final String displayName;
  final double lat;
  final double lng;
  AddressSuggestion({required this.displayName, required this.lat, required this.lng});
}

class GeocodingService {
  static final GeocodingService _instance = GeocodingService._();
  factory GeocodingService() => _instance;
  GeocodingService._();

  // OpenStreetMap Nominatim endpoints (read-only usage)
  static const _base = 'https://nominatim.openstreetmap.org';

  Future<String?> reverseGeocode({required double lat, required double lng}) async {
    try {
      final uri = Uri.parse('$_base/reverse?format=jsonv2&lat=$lat&lon=$lng');
      final res = await http.get(uri, headers: {'Accept': 'application/json', 'User-Agent': 'mapsreimagined-app'});
      if (res.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      return (data['display_name'] as String?)?.trim();
    } catch (e) {
      debugPrint('reverseGeocode error: $e');
      return null;
    }
  }

  Future<List<AddressSuggestion>> search(String query) async {
    if (query.trim().length < 3) return [];
    try {
      final uri = Uri.parse('$_base/search?format=jsonv2&q=${Uri.encodeQueryComponent(query)}&limit=5');
      final res = await http.get(uri, headers: {'Accept': 'application/json', 'User-Agent': 'mapsreimagined-app'});
      if (res.statusCode != 200) return [];
      final list = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
      return list.map((e) {
        final m = e as Map<String, dynamic>;
        return AddressSuggestion(
          displayName: (m['display_name'] as String?)?.trim() ?? 'Unknown',
          lat: double.tryParse(m['lat']?.toString() ?? '') ?? 0,
          lng: double.tryParse(m['lon']?.toString() ?? '') ?? 0,
        );
      }).toList();
    } catch (e) {
      debugPrint('geocode search error: $e');
      return [];
    }
  }
}
