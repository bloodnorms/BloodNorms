// ============================================================================
// BloodNorms | location_service.dart
// 100% Free Pan-India OpenStreetMap (OSM) Services:
// - Live Device GPS via geolocator
// - OpenStreetMap Nominatim search & reverse geocoding (Zero Fake Fallbacks)
// - Live OpenStreetMap Overpass & Nominatim blood bank discovery for ANY city
// ============================================================================

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../constants/app_constants.dart';
import '../models/blood_bank_model.dart';
import '../utils/geo_utils.dart';

class PlaceSearchResult {
  final String displayName;
  final double lat;
  final double lng;
  final String? pincode;
  final String? city;
  final String? locality;

  PlaceSearchResult({
    required this.displayName,
    required this.lat,
    required this.lng,
    this.pincode,
    this.city,
    this.locality,
  });
}

class LocationService {
  static const String osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String osmUserAgent =
      'BloodNorms-Emergency-Finder/1.0 (ops@bloodnorms.org)';
  static const String _overpassUrl = 'https://overpass-api.de/api/interpreter';

  /// Get current GPS coordinates from the device
  static Future<Position?> getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
    } catch (e) {
      debugPrint('Error getting GPS location: $e');
      return null;
    }
  }

  static Map<String, String> _osmHeaders() => {
    if (!kIsWeb) 'User-Agent': osmUserAgent,
    'Accept': 'application/json',
  };

  /// Search OpenStreetMap Nominatim for any place, hospital, city, or pincode in India.
  /// Returns empty list honestly if nothing matches.
  static Future<List<PlaceSearchResult>> searchPlace(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return [];

    final isPin = RegExp(r'^[1-9][0-9]{5}$').hasMatch(trimmed);
    final url = Uri.parse(
      isPin
          ? 'https://nominatim.openstreetmap.org/search?postalcode=${Uri.encodeComponent(trimmed)}&country=India&format=json&addressdetails=1&limit=5'
          : 'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(trimmed)}&format=json&addressdetails=1&countrycodes=in&limit=5',
    );

    try {
      final response = await http
          .get(url, headers: _osmHeaders())
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final parsed = data
            .map((item) {
              final lat = double.tryParse(item['lat']?.toString() ?? '');
              final lng = double.tryParse(item['lon']?.toString() ?? '');
              if (lat == null || lng == null) return null;
              final addr = item['address'] as Map<String, dynamic>?;
              final postcode = addr?['postcode']?.toString();
              final city =
                  addr?['city'] ??
                  addr?['town'] ??
                  addr?['district'] ??
                  addr?['state'];
              final locality =
                  addr?['neighbourhood'] ??
                  addr?['suburb'] ??
                  addr?['residential'] ??
                  addr?['hospital'];

              return PlaceSearchResult(
                displayName: item['display_name']?.toString() ?? trimmed,
                lat: lat,
                lng: lng,
                pincode: postcode,
                city: city?.toString(),
                locality: locality?.toString(),
              );
            })
            .whereType<PlaceSearchResult>()
            .toList();
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (e) {
      debugPrint('Nominatim geocode error: $e');
    }

    // Backend proxy fallback (avoids browser CORS/User-Agent restrictions)
    try {
      final proxyUri = Uri.parse(
        '${AppConstants.apiBaseUrl}/api/emergency-concierge?action=geocode&q=${Uri.encodeComponent(trimmed)}',
      );
      final proxyRes = await http
          .get(proxyUri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 7));
      if (proxyRes.statusCode == 200) {
        final body = jsonDecode(proxyRes.body) as Map<String, dynamic>;
        final loc = body['location'] as Map<String, dynamic>?;
        final lat = (loc?['lat'] as num?)?.toDouble();
        final lng = (loc?['lng'] as num?)?.toDouble();
        if (body['ok'] == true && lat != null && lng != null) {
          return [
            PlaceSearchResult(
              displayName: loc?['name']?.toString() ?? trimmed,
              lat: lat,
              lng: lng,
              city: loc?['city']?.toString(),
              locality: loc?['area']?.toString(),
            ),
          ];
        }
      }
    } catch (e) {
      debugPrint('Backend geocode fallback notice: $e');
    }

    return [];
  }

  /// Reverse geocode coordinates to a readable locality using OpenStreetMap Nominatim
  static Future<String?> reverseGeocode(double lat, double lng) async {
    final url = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json&addressdetails=1',
    );

    try {
      final response = await http
          .get(url, headers: _osmHeaders())
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final addr = data['address'] as Map<String, dynamic>?;

        if (addr != null) {
          final locality =
              addr['neighbourhood'] ??
              addr['suburb'] ??
              addr['residential'] ??
              addr['road'] ??
              addr['village'];

          final city =
              addr['city'] ??
              addr['town'] ??
              addr['district'] ??
              addr['state_district'];
          final state = addr['state'];
          final postcode = addr['postcode'];

          final parts = <String>[];
          if (locality != null && locality.toString().isNotEmpty)
            parts.add(locality.toString());
          if (city != null && city.toString().isNotEmpty)
            parts.add(city.toString());
          if (state != null && state.toString().isNotEmpty)
            parts.add(state.toString());

          String formatted = parts.join(', ');
          if (postcode != null && postcode.toString().isNotEmpty) {
            formatted += ' - $postcode';
          }

          if (formatted.isNotEmpty) return formatted;
        }

        final displayName = data['display_name']?.toString();
        if (displayName != null && displayName.isNotEmpty) {
          return displayName;
        }
      }
    } catch (e) {
      debugPrint('Nominatim reverse geocode error: $e');
    }

    return null;
  }

  /// Discover real public blood banks anywhere in India via BloodNorms Overpass/OSM proxy
  /// (and direct Overpass/Nominatim fallback) when searching around (lat, lng).
  static Future<List<BloodBankModel>> findExternalBloodBanksNearby(
    double lat,
    double lng, {
    String? bloodGroup,
    int radiusMeters = 35000,
    int limit = 10,
  }) async {
    if ((lat - AppConstants.defaultLat).abs() < 0.001 &&
        (lng - AppConstants.defaultLng).abs() < 0.001) {
      return [];
    }

    // 0. Server-side Overpass + Nominatim endpoint (works identically on Web, Android & iOS with zero CORS/406 errors)
    try {
      final radiusKm = (radiusMeters / 1000).clamp(10, 100).round();
      final bgQuery = (bloodGroup != null && bloodGroup.isNotEmpty)
          ? '&bg=${Uri.encodeComponent(bloodGroup)}'
          : '';
      final proxyUri = Uri.parse(
        '${AppConstants.apiBaseUrl}/api/emergency-concierge?action=nearby_banks&lat=$lat&lng=$lng&limit=$limit&radius_km=$radiusKm$bgQuery',
      );
      final proxyRes = await http
          .get(proxyUri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 9));
      if (proxyRes.statusCode == 200) {
        final decoded = jsonDecode(proxyRes.body) as Map<String, dynamic>;
        final rawList = (decoded['banks'] as List?) ?? [];
        final parsed = rawList
            .map(
              (e) =>
                  BloodBankModel.fromJson(Map<String, dynamic>.from(e as Map)),
            )
            .where((b) => b.latitude != null && b.longitude != null)
            .toList();
        if (parsed.isNotEmpty) {
          parsed.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
          return parsed.take(limit).toList();
        }
      }
    } catch (e) {
      debugPrint('Backend Overpass proxy notice: $e');
    }

    // 1. Direct Overpass API fallback (mobile/desktop native)
    if (!kIsWeb) {
      try {
        final query =
            '[out:json][timeout:6];(node["amenity"="blood_bank"](around:$radiusMeters,$lat,$lng);way["amenity"="blood_bank"](around:$radiusMeters,$lat,$lng);node["healthcare"="blood_bank"](around:$radiusMeters,$lat,$lng);way["healthcare"="blood_bank"](around:$radiusMeters,$lat,$lng););out center ${limit * 2};';
        final response = await http
            .post(
              Uri.parse(_overpassUrl),
              headers: {
                'Content-Type': 'application/x-www-form-urlencoded',
                'Accept': 'application/json',
                'User-Agent': osmUserAgent,
              },
              body: 'data=${Uri.encodeComponent(query)}',
            )
            .timeout(const Duration(seconds: 6));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final elements = (data['elements'] as List?) ?? [];
          final results = <BloodBankModel>[];

          for (final el in elements) {
            final map = Map<String, dynamic>.from(el as Map);
            final tags = map['tags'] as Map<String, dynamic>? ?? {};
            final name = (tags['name'] ?? tags['name:en'])?.toString().trim();
            final bLat = (map['lat'] ?? map['center']?['lat'] as num?)
                ?.toDouble();
            final bLng = (map['lon'] ?? map['center']?['lon'] as num?)
                ?.toDouble();
            if (name == null || name.isEmpty || bLat == null || bLng == null)
              continue;

            final distKm = calculateHaversineDistanceKm(lat, lng, bLat, bLng);
            final phone =
                (tags['phone'] ?? tags['contact:phone'])?.toString().trim() ??
                '';
            final addrParts = [
              tags['addr:street']?.toString(),
              (tags['addr:suburb'] ?? tags['addr:neighbourhood'])?.toString(),
              (tags['addr:city'] ?? tags['addr:district'])?.toString(),
            ].where((s) => s != null && s.isNotEmpty).cast<String>().toList();

            results.add(
              BloodBankModel(
                id: 'osm-${map['id']}',
                name: name,
                address: addrParts.isNotEmpty
                    ? addrParts.join(', ')
                    : (tags['addr:full']?.toString() ??
                          'OpenStreetMap Listed Centre'),
                city: (tags['addr:city'] ?? tags['addr:district'] ?? '')
                    .toString(),
                phones: phone.isNotEmpty ? [phone] : [],
                is24x7: RegExp(
                  r'24/?7',
                ).hasMatch(tags['opening_hours']?.toString() ?? ''),
                distanceKm: double.parse(distKm.toStringAsFixed(1)),
                stockUnits: 0,
                stockFreshness: 'unknown',
                trustScore: 0,
                trustLabel: 'OSM Directory',
                latitude: bLat,
                longitude: bLng,
                isPartnerVerified: false,
              ),
            );
          }

          results.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
          if (results.isNotEmpty) return results.take(limit).toList();
        }
      } catch (e) {
        debugPrint('Overpass blood bank search notice: $e');
      }
    }

    // 2. Bounded Nominatim search for "blood bank" within ~30 km box
    try {
      const delta = 0.28;
      final viewbox =
          '${lng - delta},${lat + delta},${lng + delta},${lat - delta}';
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=blood+bank&countrycodes=in&viewbox=${Uri.encodeComponent(viewbox)}&bounded=1&format=json&addressdetails=1&limit=$limit',
      );
      final response = await http
          .get(url, headers: _osmHeaders())
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List;
        final results = <BloodBankModel>[];
        for (final item in data) {
          final bLat = double.tryParse(item['lat']?.toString() ?? '');
          final bLng = double.tryParse(item['lon']?.toString() ?? '');
          if (bLat == null || bLng == null) continue;
          final addr = item['address'] as Map<String, dynamic>?;
          final distKm = calculateHaversineDistanceKm(lat, lng, bLat, bLng);
          results.add(
            BloodBankModel(
              id: 'nom-${item['place_id']}',
              name: item['name']?.toString().isNotEmpty == true
                  ? item['name'].toString()
                  : (item['display_name']?.toString().split(',').first ??
                        'Blood Bank'),
              address: item['display_name']?.toString() ?? '',
              city: (addr?['city'] ?? addr?['town'] ?? addr?['district'] ?? '')
                  .toString(),
              phones: const [],
              is24x7: false,
              distanceKm: double.parse(distKm.toStringAsFixed(1)),
              stockUnits: 0,
              stockFreshness: 'unknown',
              trustScore: 0,
              trustLabel: 'OSM Directory',
              latitude: bLat,
              longitude: bLng,
              isPartnerVerified: false,
            ),
          );
        }
        results.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
        return results;
      }
    } catch (e) {
      debugPrint('Nominatim bounded blood bank search notice: $e');
    }

    return [];
  }
}
