// ============================================================================
// BloodNorms | blood_request_service.dart
// Requester emergency workflows: request creation, lifecycle, and streams
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/models/donor_card_model.dart';
import '../../../shared/services/backend_dispatch_client.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../donor/services/donor_auth_service.dart';
import 'prescription_slip_service.dart';
import 'request_lifecycle_service.dart';
import 'request_search_service.dart';

class BloodRequestService {
  static final BloodRequestService _instance = BloodRequestService._internal();
  factory BloodRequestService() => _instance;
  BloodRequestService._internal();

  SupabaseClient? get _client => SupabaseService().client;

  /// Find nearby eligible donors via live geo query or RPC fallback
  Future<List<DonorCardModel>> findNearbyDonors({
    required double lat,
    required double lng,
    required String bloodGroup,
    bool allowCompatible = true,
    double radiusKm = 30.0,
    String? excludePhone,
    bool redactPhone = true,
  }) => RequestSearchService().findNearbyDonors(
    lat: lat,
    lng: lng,
    bloodGroup: bloodGroup,
    allowCompatible: allowCompatible,
    radiusKm: radiusKm,
    excludePhone: excludePhone,
    redactPhone: redactPhone,
  );

  /// Create blood emergency request and trigger automated donor dispatch
  Future<String> createRequest({
    required String bloodGroup,
    required String component,
    required int unitsNeeded,
    required String urgency,
    required String hospitalName,
    required String hospitalArea,
    required double lat,
    required double lng,
    required String requesterName,
    required String requesterPhone,
    String? patientFirstName,
    int? patientAge,
    String? note,
    bool allowCompatible = false,
  }) async {
    final normalizedPhone = DonorAuthService.normalizeIndianPhone(
      requesterPhone,
    );
    if (normalizedPhone == null) {
      throw ArgumentError('Valid 10-digit Indian mobile number is required.');
    }

    final cleanHospital = hospitalName.trim();
    final cleanPatient =
        (patientFirstName != null && patientFirstName.trim().isNotEmpty)
        ? patientFirstName.trim()
        : requesterName.trim();
    if (cleanHospital.isEmpty || cleanPatient.isEmpty) {
      throw ArgumentError('Hospital name and patient name are required.');
    }

    final cleanNote = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : null;
    final neededHours = switch (urgency.trim().toLowerCase()) {
      'now' || 'critical' => 2,
      'within_6h' || '6h' => 6,
      'within_24h' || '24h' => 24,
      _ => 4,
    };

    double effectiveLat = lat;
    double effectiveLng = lng;
    if ((effectiveLat - AppConstants.defaultLat).abs() < 0.001 &&
        (effectiveLng - AppConstants.defaultLng).abs() < 0.001) {
      final query = hospitalArea.isNotEmpty && hospitalArea != cleanHospital
          ? '$cleanHospital, $hospitalArea'
          : cleanHospital;
      final geocoded = await LocationService.searchPlace(query);
      if (geocoded.isNotEmpty) {
        effectiveLat = geocoded.first.lat;
        effectiveLng = geocoded.first.lng;
      }
    }

    final client = _client;
    if (client != null) {
      try {
        final userId = client.auth.currentUser?.id;
        final res = await client
            .from('requests')
            .insert({
              if (userId != null) 'requester_id': userId,
              'patient_first_name': cleanPatient,
              if (patientAge != null) 'patient_age': patientAge,
              'blood_group': bloodGroup,
              'component': component,
              'units_needed': unitsNeeded,
              'urgency': urgency,
              'needed_by': DateTime.now()
                  .add(Duration(hours: neededHours))
                  .toIso8601String(),
              'hospital_name': cleanHospital,
              'hospital_lat': effectiveLat,
              'hospital_lng': effectiveLng,
              'hospital_area': hospitalArea.trim(),
              'requester_name': requesterName.trim().isNotEmpty
                  ? requesterName.trim()
                  : cleanPatient,
              'requester_phone': normalizedPhone,
              'allow_compatible': allowCompatible,
              if (cleanNote != null) 'message_text': cleanNote,
              'origin': 'web',
              'current_ring_km': 30.0,
              'status': 'searching',
            })
            .select('id')
            .single();

        final reqId = res['id']?.toString();
        if (reqId != null && reqId.isNotEmpty) {
          try {
            await client.rpc(
              'dispatch_request_to_donors',
              params: {
                'p_request_id': reqId,
                'p_hospital_lat': effectiveLat,
                'p_hospital_lng': effectiveLng,
                'p_blood_group': bloodGroup,
                'p_allow_compatible': allowCompatible,
                'p_radius_km': 30.0,
              },
            );
          } catch (rpcErr) {
            debugPrint('dispatch_request_to_donors RPC notice: $rpcErr');
          }

          // Trigger real Meta WhatsApp alerts + Twilio Voice calls immediately
          await BackendDispatchClient.triggerDispatch(reqId, radiusKm: 30.0);
          return reqId;
        }
      } catch (e) {
        debugPrint('Supabase createRequest error: $e');
        rethrow;
      }
    }
    throw StateError(
      'Supabase client is not initialized; cannot send real emergency request.',
    );
  }

  /// Get contacts for an active request
  Future<List<DonorCardModel>> getRequestContacts(
    String requestId, {
    String? excludePhone,
    double? hospitalLat,
    double? hospitalLng,
  }) => RequestSearchService().getRequestContacts(
    requestId,
    excludePhone: excludePhone,
    hospitalLat: hospitalLat,
    hospitalLng: hospitalLng,
  );

  /// Realtime stream for request row
  Stream<Map<String, dynamic>?> streamRequest(String requestId) {
    final client = _client;
    if (client == null) return Stream.value(null);
    return client
        .from('requests')
        .stream(primaryKey: ['id'])
        .eq('id', requestId)
        .map((rows) => rows.isNotEmpty ? rows.first : null);
  }

  /// Realtime stream for request contacts
  Stream<List<Map<String, dynamic>>> streamRequestContacts(String requestId) {
    final client = _client;
    if (client == null) return Stream.value([]);
    return client
        .from('request_contacts')
        .stream(primaryKey: ['id'])
        .eq('request_id', requestId);
  }

  /// Get single request by ID
  Future<Map<String, dynamic>?> getRequest(String requestId) async {
    final client = _client;
    if (client != null) {
      try {
        return await client
            .from('requests')
            .select()
            .eq('id', requestId)
            .maybeSingle();
      } catch (e) {
        debugPrint('getRequest error: $e');
      }
    }
    return null;
  }

  /// Get active emergency requests
  Future<List<Map<String, dynamic>>> getActiveRequests() async {
    final client = _client;
    if (client != null) {
      try {
        final res = await client
            .from('requests')
            .select()
            .order('created_at', ascending: false)
            .limit(10);
        return List<Map<String, dynamic>>.from(res);
      } catch (e) {
        debugPrint('getActiveRequests error: $e');
      }
    }
    return [];
  }

  /// Widen request search radius
  Future<bool> widenRequest(
    String requestId,
    double newRadiusKm, {
    int wave = 1,
  }) => RequestLifecycleService().widenRequest(
    requestId,
    newRadiusKm,
    wave: wave,
  );

  /// Close or cancel active request
  Future<bool> closeRequest(
    String requestId, {
    String outcome = 'resolved',
    String? status,
  }) => RequestLifecycleService().closeRequest(
    requestId,
    outcome: outcome,
    status: status,
  );

  /// Upload prescription slip image to Supabase Storage
  Future<String?> uploadPrescriptionSlip({
    required Uint8List bytes,
    required String fileName,
  }) => PrescriptionSlipService().uploadPrescriptionSlip(
    bytes: bytes,
    fileName: fileName,
  );
}
