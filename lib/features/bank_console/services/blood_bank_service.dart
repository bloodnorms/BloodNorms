// ============================================================================
// BloodNorms | blood_bank_service.dart
// Pan-India Blood Bank Discovery:
// 1) Verified Partner Blood Banks + Stock from Supabase within radius
// 2) Live OpenStreetMap Blood Banks when in a new region without partner banks
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/models/blood_bank_model.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/utils/geo_utils.dart';
import 'blood_bank_cache.dart';

class BloodBankService {
  static final BloodBankService _instance = BloodBankService._internal();
  factory BloodBankService() => _instance;
  BloodBankService._internal();

  SupabaseClient? get _client => SupabaseService().client;

  /// Find nearest verified DB banks around (lat, lng) within 100 km;
  /// if none registered in that city, discovers real OSM blood banks nearby.
  Future<List<BloodBankModel>> getNearestBanks({
    required double lat,
    required double lng,
    String? bloodGroup,
    String component = 'whole_blood',
  }) async {
    final isNationalCentroid =
        (lat - AppConstants.defaultLat).abs() < 0.001 &&
        (lng - AppConstants.defaultLng).abs() < 0.001;

    // Never return far-away banks (~500km) when user hasn't picked a city/GPS location yet.
    if (isNationalCentroid) {
      return [];
    }

    final partnerBanks = <BloodBankModel>[];
    final client = _client;
    if (client != null) {
      try {
        final res = await client.rpc(
          'find_nearby_banks_with_stock',
          params: {
            'p_lat': lat,
            'p_lng': lng,
            'p_blood_group': bloodGroup ?? 'O+',
            'p_radius_km': 50.0,
          },
        );

        if (res is List && res.isNotEmpty) {
          partnerBanks.addAll(
            res
                .map(
                  (item) =>
                      BloodBankModel.fromJson(Map<String, dynamic>.from(item)),
                )
                .where((b) => _isWithinRadiusKm(lat, lng, b, 100.0)),
          );
        }
      } catch (e) {
        debugPrint('find_nearby_banks_with_stock RPC error: $e');
      }

      if (partnerBanks.isEmpty) {
        try {
          final res = await client.rpc(
            'nearest_banks',
            params: {
              'p_lat': lat,
              'p_lng': lng,
              'p_group': bloodGroup,
              'p_component': component,
              'p_limit': 10,
              'p_max_km': 100.0,
            },
          );

          if (res is List && res.isNotEmpty) {
            partnerBanks.addAll(
              res
                  .map(
                    (item) => BloodBankModel.fromJson(
                      Map<String, dynamic>.from(item),
                    ),
                  )
                  .where((b) => _isWithinRadiusKm(lat, lng, b, 100.0)),
            );
          }
        } catch (e) {
          debugPrint('nearest_banks RPC error: $e');
        }
      }

      // Direct geo-filtered query from blood_banks (strictly <= 100 km)
      if (partnerBanks.isEmpty) {
        try {
          final res = await client.from('blood_banks').select().limit(50);
          if (res.isNotEmpty) {
            for (final item in res) {
              final map = Map<String, dynamic>.from(item);
              final bLat = (map['lat'] as num?)?.toDouble();
              final bLng = (map['lng'] as num?)?.toDouble();
              if (bLat == null || bLng == null) continue;
              final distKm = calculateHaversineDistanceKm(lat, lng, bLat, bLng);
              if (distKm > 100.0) continue;
              map['distance_km'] = double.parse(distKm.toStringAsFixed(1));
              partnerBanks.add(BloodBankModel.fromJson(map));
            }
          }
        } catch (e) {
          debugPrint('direct blood_banks select error: $e');
        }
      }
    }

    partnerBanks.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

    // Discover real public blood banks via OpenStreetMap Overpass whenever we don't have
    // nearby partner banks inside the immediate 25 km city radius.
    final hasClosePartner =
        partnerBanks.isNotEmpty && partnerBanks.first.distanceKm <= 25.0;
    if (!hasClosePartner) {
      final externalBanks = await LocationService.findExternalBloodBanksNearby(
        lat,
        lng,
        bloodGroup: bloodGroup,
      );
      if (externalBanks.isNotEmpty) {
        final merged = <BloodBankModel>[...partnerBanks];
        final seenNames = merged
            .map((b) => b.name.toLowerCase().trim())
            .toSet();
        for (final ext in externalBanks) {
          final key = ext.name.toLowerCase().trim();
          if (!seenNames.contains(key) &&
              _isWithinRadiusKm(lat, lng, ext, 100.0)) {
            seenNames.add(key);
            merged.add(ext);
          }
        }
        merged.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
        if (partnerBanks.isNotEmpty) cacheBloodBanks(partnerBanks);
        return merged;
      }
    }

    if (partnerBanks.isNotEmpty) {
      cacheBloodBanks(partnerBanks);
      return partnerBanks;
    }

    // Offline cache fallback only if within 100 km of requested coordinates
    final cached = await getCachedBloodBanks();
    final nearbyCached = cached
        .where((b) => _isWithinRadiusKm(lat, lng, b, 100.0))
        .toList();
    if (nearbyCached.isNotEmpty) {
      nearbyCached.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      return nearbyCached;
    }

    return [];
  }

  bool _isWithinRadiusKm(
    double lat,
    double lng,
    BloodBankModel b,
    double maxKm,
  ) {
    if (b.latitude != null && b.longitude != null) {
      return calculateHaversineDistanceKm(
            lat,
            lng,
            b.latitude!,
            b.longitude!,
          ) <=
          maxKm;
    }
    return b.distanceKm <= maxKm;
  }

  Future<void> cacheBloodBanks(List<BloodBankModel> banks) =>
      BloodBankCache.cache(banks);

  Future<List<BloodBankModel>> getCachedBloodBanks() => BloodBankCache.get();

  Future<String?> _resolveDefaultBankId(SupabaseClient client) async {
    try {
      final rows = await client.from('blood_banks').select('id').limit(1);
      if (rows.isNotEmpty) return rows.first['id']?.toString();
    } catch (_) {}
    return null;
  }

  /// Get blood bank stock by component
  Future<Map<String, int>> getBankStock({
    String? bankId,
    String component = 'whole_blood',
  }) async {
    final map = <String, int>{
      'A+': 0,
      'A-': 0,
      'B+': 0,
      'B-': 0,
      'AB+': 0,
      'AB-': 0,
      'O+': 0,
      'O-': 0,
    };
    final client = _client;
    if (client == null) return map;
    final bId = bankId ?? await _resolveDefaultBankId(client);
    if (bId == null) return map;

    try {
      final res = await client
          .from('bank_stock')
          .select('blood_group, units')
          .eq('bank_id', bId)
          .eq('component', component);

      for (var row in res) {
        final group = row['blood_group']?.toString() ?? '';
        final units = (row['units'] as num?)?.toInt() ?? 0;
        if (group.isNotEmpty) map[group] = units;
      }
    } catch (e) {
      debugPrint('getBankStock error: $e');
    }
    return map;
  }

  /// Update bank stock in batch
  Future<int> setBankStock(
    List<Map<String, dynamic>> rows, {
    String? bankId,
  }) async {
    final client = _client;
    if (client == null) return 0;
    final bId = bankId ?? await _resolveDefaultBankId(client);
    if (bId == null) return 0;

    try {
      final formattedRows = rows
          .map(
            (r) => {
              'bank_id': bId,
              'blood_group': r['group'] ?? r['blood_group'],
              'component': r['component'] ?? 'whole_blood',
              'units': r['units'] ?? 0,
              'source': 'bank_console',
            },
          )
          .toList();

      final res = await client.rpc(
        'bank_set_stock',
        params: {'p_rows': formattedRows},
      );
      return (res as num).toInt();
    } catch (e) {
      debugPrint('setBankStock RPC error: $e');
      return 0;
    }
  }

  /// Confirm donation via 6-digit verification code
  Future<Map<String, dynamic>> confirmBankDonation({
    required String code,
    String? donorLast4,
  }) async {
    final client = _client;
    if (client != null) {
      try {
        final params = <String, dynamic>{'p_code': code};
        if (donorLast4 != null && donorLast4.isNotEmpty) {
          params['p_donor_last4'] = donorLast4;
        }
        final res = await client.rpc('bank_confirm_donation', params: params);
        if (res is Map) {
          return Map<String, dynamic>.from(res);
        }
      } catch (e) {
        debugPrint('bank_confirm_donation error: $e');
        return {'ok': false, 'error': e.toString()};
      }
    }
    return {'ok': false, 'error': 'Database connection error'};
  }

  /// Get list of all connected blood banks
  Future<List<Map<String, dynamic>>> getBanks() async {
    final client = _client;
    if (client != null) {
      try {
        final res = await client
            .from('blood_banks')
            .select()
            .order('name', ascending: true);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getBanks error: $e');
      }
    }
    return [];
  }
}
