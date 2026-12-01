// ============================================================================
// BloodNorms | blood_request_service.dart
// Requester emergency workflows: request creation, lifecycle, and streams
// ============================================================================

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/models/donor_card_model.dart';
import '../../../shared/services/backend_dispatch_client.dart';
import '../../../shared/services/supabase_service.dart';
import 'prescription_slip_service.dart';
import 'request_lifecycle_service.dart';
import 'request_search_service.dart';

class BloodRequestService {
  static final BloodRequestService _instance = BloodRequestService._internal();
  factory BloodRequestService() => _instance;
  BloodRequestService._internal();

  SupabaseClient? get _client => SupabaseService().client;

  /// Find nearby eligible donors via RPC or live table query
  Future<List<DonorCardModel>> findNearbyDonors({
    required double lat,
    required double lng,
    required String bloodGroup,
    bool allowCompatible = true,
    double radiusKm = 30.0,
  }) =>
      RequestSearchService().findNearbyDonors(
        lat: lat, lng: lng, bloodGroup: bloodGroup,
        allowCompatible: allowCompatible, radiusKm: radiusKm,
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
    String formattedPhone = requesterPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (!formattedPhone.startsWith('+')) {
      if (formattedPhone.length == 10) {
        formattedPhone = '+91$formattedPhone';
      } else if (formattedPhone.startsWith('91') && formattedPhone.length == 12) {
        formattedPhone = '+$formattedPhone';
      }
    }

    final client = _client;
    if (client != null) {
      try {
        final userId = client.auth.currentUser?.id;
        final res = await client.from('requests').insert({
          if (userId != null) 'requester_id': userId,
          'patient_first_name': (patientFirstName != null && patientFirstName.isNotEmpty)
              ? patientFirstName
              : (requesterName.isNotEmpty ? requesterName : 'Patient'),
          'patient_age': patientAge ?? 35,
          'relation': 'family',
          'requester_relation': 'family',
          'blood_group': bloodGroup,
          'component': component,
          'units_needed': unitsNeeded,
          'urgency': urgency,
          'needed_by': DateTime.now().add(const Duration(hours: 4)).toIso8601String(),
          'hospital_name': hospitalName,
          'hospital_lat': lat,
          'hospital_lng': lng,
          'hospital_area': hospitalArea,
          'requester_name': requesterName,
          'requester_phone': formattedPhone,
          'allow_compatible': allowCompatible,
          'message_text': note,
          'note': note,
          'status': 'searching',
        }).select('id').single();

        final reqId = res['id']?.toString();
        if (reqId != null && reqId.isNotEmpty) {
          try {
            await client.rpc('dispatch_request_to_donors', params: {
              'p_request_id': reqId,
              'p_hospital_lat': lat,
              'p_hospital_lng': lng,
              'p_blood_group': bloodGroup,
              'p_allow_compatible': allowCompatible,
              'p_radius_km': 30.0,
            });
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
    throw StateError('Supabase client is not initialized; cannot send real emergency request.');
  }

  /// Get contacts for an active request
  Future<List<DonorCardModel>> getRequestContacts(String requestId) =>
      RequestSearchService().getRequestContacts(requestId);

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
  Future<bool> widenRequest(String requestId, double newRadiusKm, {int wave = 1}) =>
      RequestLifecycleService().widenRequest(requestId, newRadiusKm, wave: wave);

  /// Close or cancel active request
  Future<bool> closeRequest(
    String requestId, {
    String outcome = 'resolved',
    String? status,
  }) =>
      RequestLifecycleService().closeRequest(requestId, outcome: outcome, status: status);

  /// Upload prescription slip image to Supabase Storage
  Future<String?> uploadPrescriptionSlip({
    required Uint8List bytes,
    required String fileName,
  }) =>
      PrescriptionSlipService().uploadPrescriptionSlip(
        bytes: bytes,
        fileName: fileName,
      );
}
