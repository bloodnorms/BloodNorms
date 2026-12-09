// ============================================================================
// BloodNorms | donor_alert_service.dart
// Donor emergency alert responses, donation code generation, and history
// ============================================================================

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../shared/constants/blood_groups.dart';
import '../../../shared/models/request_alert_model.dart';
import '../../../shared/services/backend_dispatch_client.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/utils/geo_utils.dart';
import '../../../shared/utils/phone_utils.dart';
import 'donor_auth_service.dart';

class DonorAlertService {
  static final DonorAlertService _instance = DonorAlertService._internal();
  factory DonorAlertService() => _instance;
  DonorAlertService._internal();

  SupabaseClient? get _client => SupabaseService().client;

  /// Get live emergency alerts for donor (compatible blood groups, geo-sorted, zero post-accept waiting lockout)
  Future<List<RequestAlertModel>> getDonorAlerts({
    String? bloodGroup,
    double? lat,
    double? lng,
    double? maxRadiusKm,
    String? donorId,
    String? excludePhone,
  }) async {
    final client = _client;
    if (client != null) {
      try {
        final selfPhones = <String>[
          if (excludePhone != null && excludePhone.trim().isNotEmpty)
            excludePhone.trim(),
        ];

        final res = await client
            .from('requests')
            .select()
            .eq('status', 'searching')
            .order('created_at', ascending: false)
            .limit(30);

        final respondedRequestIds = <String>{};
        if (donorId != null && donorId.isNotEmpty) {
          try {
            final dRow = await client
                .from('donors')
                .select('phone, whatsapp_number')
                .eq('id', donorId)
                .maybeSingle();
            if (dRow != null) {
              final p1 = dRow['phone']?.toString();
              final p2 = dRow['whatsapp_number']?.toString();
              if (p1 != null && p1.isNotEmpty) selfPhones.add(p1);
              if (p2 != null && p2.isNotEmpty) selfPhones.add(p2);
            }
          } catch (_) {}
          try {
            final rc = await client
                .from('request_contacts')
                .select('request_id, status')
                .eq('donor_id', donorId);
            for (final row in rc) {
              final st = row['status']?.toString() ?? '';
              if ([
                'accepted',
                'on_the_way',
                'arrived',
                'donated',
                'declined',
                'ineligible',
              ].contains(st)) {
                final rid = row['request_id']?.toString();
                if (rid != null) respondedRequestIds.add(rid);
              }
            }
          } catch (_) {}
        }

        final donorBg = BloodGroup.fromString(bloodGroup);
        final hasGeo = lat != null && lng != null && lat != 0.0 && lng != 0.0;
        final capKm = max(maxRadiusKm ?? 50.0, 50.0);
        final matched = <({double distKm, RequestAlertModel model})>[];

        for (final raw in res) {
          final map = Map<String, dynamic>.from(raw);
          final id = map['id']?.toString() ?? '';
          if (respondedRequestIds.contains(id)) continue;

          // Never show an alert created from the donor's own phone number
          final reqPhone = map['requester_phone']?.toString();
          if (selfPhones.any((p) => PhoneUtils.isSamePhone(reqPhone, p))) {
            continue;
          }

          final reqBg = BloodGroup.fromString(map['blood_group']?.toString());
          if (donorBg != null && reqBg != null && !donorBg.canDonateTo(reqBg)) {
            continue;
          }

          final model = RequestAlertModel.fromJson(map);
          double distKm = 0.0;
          if (hasGeo) {
            distKm = calculateHaversineDistanceKm(
              lat,
              lng,
              model.lat,
              model.lng,
            );
            if (distKm > capKm) continue;
          }
          matched.add((distKm: distKm, model: model));
        }

        if (hasGeo) {
          matched.sort((a, b) => a.distKm.compareTo(b.distKm));
        }
        return matched.map((m) => m.model).take(15).toList();
      } catch (e) {
        debugPrint('getDonorAlerts error: $e');
      }
    }
    return [];
  }

  /// Accept emergency donor alert and retrieve/generate donation code
  Future<String?> acceptDonorAlert({
    required String requestId,
    required String donorId,
  }) async {
    if (!DonorAuthService.isValidUuid(requestId) ||
        !DonorAuthService.isValidUuid(donorId)) {
      return null;
    }
    final isAuthed = await DonorAuthService.isAuthenticated();
    if (!isAuthed) return null;
    final prefs = await SharedPreferences.getInstance();
    final sessionDonorId =
        prefs.getString(DonorAuthService.kDonorIdKey)?.trim() ?? '';
    if (sessionDonorId != donorId.trim()) return null;

    final client = _client;
    if (client != null) {
      try {
        // Prevent self-acceptance and late acceptance on already-closed/full requests
        final reqCheck = await client
            .from('requests')
            .select('requester_phone, status, donors_accepted')
            .eq('id', requestId)
            .maybeSingle();
        final reqStatus = reqCheck?['status']?.toString() ?? '';
        final reqAccepted =
            (reqCheck?['donors_accepted'] as num?)?.toInt() ?? 0;
        if ([
              'fulfilled',
              'cancelled',
              'expired',
              'enough_donors',
            ].contains(reqStatus) ||
            reqAccepted >= 3) {
          return null;
        }
        final donorCheck = await client
            .from('donors')
            .select('phone, whatsapp_number')
            .eq('id', donorId)
            .maybeSingle();
        final rPhone = reqCheck?['requester_phone']?.toString();
        if (PhoneUtils.isSamePhone(rPhone, donorCheck?['phone']?.toString()) ||
            PhoneUtils.isSamePhone(
              rPhone,
              donorCheck?['whatsapp_number']?.toString(),
            )) {
          return null;
        }

        final existing = await client
            .from('request_contacts')
            .select('id, donation_code')
            .eq('request_id', requestId)
            .eq('donor_id', donorId)
            .maybeSingle();

        if (existing != null && existing['donation_code'] != null) {
          await client
              .from('request_contacts')
              .update({
                'status': 'accepted',
                'final_status': 'accepted',
                'confirmed_channel': 'app',
                'accepted_at': DateTime.now().toIso8601String(),
                'decided_at': DateTime.now().toIso8601String(),
              })
              .eq('id', existing['id']);
          await BackendDispatchClient.triggerAcceptSync(requestId, donorId);
          return existing['donation_code'].toString();
        }

        final code = (100000 + Random().nextInt(900000)).toString();
        await client.from('request_contacts').insert({
          'request_id': requestId,
          'donor_id': donorId,
          'wave_no': 1,
          'channel_used': 'app',
          'status': 'accepted',
          'final_status': 'accepted',
          'confirmed_channel': 'app',
          'donation_code': code,
          'accepted_at': DateTime.now().toIso8601String(),
          'decided_at': DateTime.now().toIso8601String(),
        });

        final req = await client
            .from('requests')
            .select('donors_accepted')
            .eq('id', requestId)
            .maybeSingle();
        final current = (req?['donors_accepted'] as num?)?.toInt() ?? 0;
        await client
            .from('requests')
            .update({
              'donors_accepted': current + 1,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', requestId);

        await BackendDispatchClient.triggerAcceptSync(requestId, donorId);
        return code;
      } catch (e) {
        debugPrint('acceptDonorAlert error: $e');
      }
    }
    return null;
  }

  /// Get active passes and past donation history
  Future<List<Map<String, dynamic>>> getDonorPastHistory(String donorId) async {
    final client = _client;
    if (client != null) {
      try {
        final combined = <Map<String, dynamic>>[];
        final contacts = await client
            .from('request_contacts')
            .select(
              'id, donation_code, accepted_at, donated_at, status, requests(hospital_name, hospital_area, blood_group)',
            )
            .eq('donor_id', donorId)
            .inFilter('status', [
              'accepted',
              'on_the_way',
              'arrived',
              'donated',
              'completed',
            ])
            .order('accepted_at', ascending: false);
        combined.addAll(List<Map<String, dynamic>>.from(contacts));

        final donations = await client
            .from('donations')
            .select(
              'id, code, confirmed_at, blood_group, units, requests(hospital_name, hospital_area)',
            )
            .eq('donor_id', donorId)
            .order('confirmed_at', ascending: false);
        final seenCodes = combined
            .map((e) => (e['donation_code'] ?? '').toString())
            .where((c) => c.isNotEmpty)
            .toSet();
        for (final d in donations) {
          final code = (d['code'] ?? '').toString();
          if (code.isEmpty || !seenCodes.contains(code)) {
            combined.add(Map<String, dynamic>.from(d));
          }
        }
        return combined;
      } catch (e) {
        debugPrint('getDonorPastHistory error: $e');
      }
    }
    return [];
  }
}
