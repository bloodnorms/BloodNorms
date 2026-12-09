// ============================================================================
// BloodNorms | donor_alerts_screen.dart
// Donor Alerts Tab — Thin Screen Composing Alert and History Cards
// Connected to Supabase requests table for real emergency dispatch alerts
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import '../widgets/donor_alert_card.dart';
import '../widgets/donor_history_card.dart';

class DonorAlertsScreen extends StatefulWidget {
  const DonorAlertsScreen({super.key});

  @override
  State<DonorAlertsScreen> createState() => _DonorAlertsScreenState();
}

class _DonorAlertsScreenState extends State<DonorAlertsScreen> {
  List<RequestAlertModel> _alerts = [];
  List<Map<String, dynamic>> _pastHistory = [];
  bool _isLoading = true;
  String? _loadError;
  String? _acceptingId;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final donorId = prefs.getString('current_donor_id');
      String? bloodGroup = prefs.getString('current_donor_blood_group');
      String? donorPhone = prefs.getString('current_donor_phone');
      final declinedIds = (donorId != null && donorId.isNotEmpty)
          ? (prefs.getStringList('donor_declined_requests_$donorId') ??
                    <String>[])
                .toSet()
          : <String>{};
      double? dLat;
      double? dLng;
      double? maxKm;

      if (donorId != null && donorId.isNotEmpty) {
        final donor = await SupabaseService().getDonor(donorId);
        if (donor != null) {
          bloodGroup = donor['blood_group']?.toString() ?? bloodGroup;
          final p = donor['phone']?.toString();
          final wa = donor['whatsapp_number']?.toString();
          if (p != null && p.isNotEmpty) {
            donorPhone = p;
          } else if (wa != null && wa.isNotEmpty) {
            donorPhone = wa;
          }
          maxKm = (donor['max_travel_km'] ?? donor['travel_radius_km'] as num?)
              ?.toDouble();
          final locs = donor['donor_location'];
          if (locs is List && locs.isNotEmpty) {
            dLat = (locs.first['home_lat'] as num?)?.toDouble();
            dLng = (locs.first['home_lng'] as num?)?.toDouble();
          } else if (locs is Map) {
            dLat = (locs['home_lat'] as num?)?.toDouble();
            dLng = (locs['home_lng'] as num?)?.toDouble();
          }
        }
      }

      final results = await SupabaseService().getDonorAlerts(
        bloodGroup: bloodGroup,
        lat: dLat,
        lng: dLng,
        maxRadiusKm: maxKm,
        donorId: donorId,
        excludePhone: donorPhone,
      );
      final filteredResults = results
          .where((a) => !declinedIds.contains(a.id))
          .toList();
      final history = (donorId != null && donorId.isNotEmpty)
          ? await SupabaseService().getDonorPastHistory(donorId)
          : <Map<String, dynamic>>[];

      if (mounted) {
        setState(() {
          _alerts = filteredResults;
          _pastHistory = history;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _loadError = 'Could not refresh alerts. Pull down to retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleAccept(RequestAlertModel alert) async {
    final prefs = await SharedPreferences.getInstance();
    final donorId = prefs.getString('current_donor_id');

    if (donorId == null || donorId.isEmpty) {
      if (mounted) context.push('/donor/login');
      return;
    }

    setState(() => _acceptingId = alert.id);

    final code = await SupabaseService().acceptDonorAlert(
      requestId: alert.id,
      donorId: donorId,
    );

    if (!mounted) return;
    setState(() => _acceptingId = null);

    if (code == null || code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to accept this request. It may already have enough donors or been closed.',
          ),
          backgroundColor: BrandColors.statusError,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadAll();
      return;
    }

    context.push('/donor/ticket/${alert.id}');
  }

  Future<void> _handleDecline(String alertId) async {
    setState(() {
      _alerts.removeWhere((a) => a.id == alertId);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final donorId = prefs.getString('current_donor_id');
      if (donorId != null && donorId.isNotEmpty) {
        final key = 'donor_declined_requests_$donorId';
        final existing = prefs.getStringList(key) ?? <String>[];
        if (!existing.contains(alertId)) {
          await prefs.setStringList(key, [...existing, alertId]);
        }
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Alert declined. You will not be notified again for this request.',
        ),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(
        title: 'Emergency Alerts',
        showBackButton: false,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: BrandColors.primaryAction,
          onRefresh: _loadAll,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            children: [
              const SpeechBubble(
                icon: Iconsax.warning_2,
                text:
                    'Emergency requests incoming. Check hospital distance and tap Accept if you can donate.',
              ),
              const SizedBox(height: 20),
              Text(
                'Live Alerts',
                style: BrandTypography.title(color: BrandColors.textPrimary),
              ),
              const SizedBox(height: 16),
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(
                      color: BrandColors.primaryAction,
                    ),
                  ),
                )
              else if (_loadError != null)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        _loadError!,
                        style: BrandTypography.body(
                          color: BrandColors.statusError,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _loadAll,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (_alerts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: BrandColors.background,
                    borderRadius: BorderRadius.circular(BrandColors.radiusCard),
                    border: Border.all(
                      color: BrandColors.borderSubtle,
                      width: 1.0,
                    ),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(
                          Iconsax.shield_tick,
                          size: 40,
                          color: BrandColors.statusSuccess,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No Emergency Alerts Nearby',
                          style: BrandTypography.title2(
                            color: BrandColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'You will be notified immediately when a patient near your location needs your blood group.',
                          style: BrandTypography.caption(
                            color: BrandColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ..._alerts.map((alert) {
                  return DonorAlertCard(
                    alert: alert,
                    isAccepting: _acceptingId == alert.id,
                    onAccept: () => _handleAccept(alert),
                    onDecline: () => _handleDecline(alert.id),
                  );
                }),
              const SizedBox(height: 16),
              Text(
                'Past Donations & Passes',
                style: BrandTypography.title3(color: BrandColors.textPrimary),
              ),
              const SizedBox(height: 12),
              if (_pastHistory.isEmpty)
                const DonorEmptyHistoryCard()
              else
                ..._pastHistory.map((item) {
                  final req = item['requests'] as Map<String, dynamic>? ?? {};
                  final hosp =
                      req['hospital_name']?.toString() ??
                      'Blood Bank / Hospital';
                  final code = (item['code'] ?? item['donation_code'] ?? '')
                      .toString()
                      .trim();
                  final date =
                      (item['confirmed_at'] ?? item['accepted_at'] ?? '')
                          .toString();
                  final displayDate = date.length >= 10
                      ? date.substring(0, 10)
                      : 'Recent';
                  final dateLabel = code.isNotEmpty
                      ? '$displayDate • Code #$code'
                      : displayDate;
                  final group =
                      (item['blood_group'] ?? req['blood_group'] ?? 'Blood')
                          .toString();
                  final status = (item['status'] ?? 'DONATED')
                      .toString()
                      .toUpperCase();

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DonorHistoryCard(
                      hospital: hosp,
                      date: dateLabel,
                      group: group,
                      status: status,
                      statusColor: BrandColors.statusSuccess,
                      statusBg: BrandColors.statusSuccessTint,
                      statusBorder: BrandColors.borderSubtle,
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
