// ============================================================================
// BloodNorms | donor_profile_screen.dart
// Donor Profile Screen — Thin Screen Composing Header, Badges & DPDP Controls
// Real Supabase donor data, DPDP Act data rights, account deletion, Arial font
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import '../services/donor_auth_service.dart';
import '../widgets/donor_dpdp_dialogs.dart';
import '../widgets/donor_privacy_card.dart';
import '../widgets/donor_profile_badges_section.dart';
import '../widgets/donor_profile_header.dart';
import '../widgets/donor_profile_location_sheet.dart';

class DonorProfileScreen extends StatefulWidget {
  const DonorProfileScreen({super.key});

  @override
  State<DonorProfileScreen> createState() => _DonorProfileScreenState();
}

class _DonorProfileScreenState extends State<DonorProfileScreen> {
  String? _donorId;
  String _name = '';
  String _phone = '';
  String _bloodGroup = '';
  double _weightKg = 0;
  int _donationsCount = 0;
  String? _trustScore;
  bool _healthClear = true;
  List<DonorBadgeModel> _badges = [];
  bool _isLoading = true;
  String? _loadError;

  String _city = '';
  String _area = '';
  double _travelRadiusKm = 10.0;
  bool _isAway = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final isAuthed = await DonorAuthService.isAuthenticated();
      if (!isAuthed) {
        if (mounted) context.go('/donor/login');
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      final dId = prefs.getString(DonorAuthService.kDonorIdKey);
      _donorId = dId;

      if (dId == null || dId.isEmpty) {
        if (mounted) context.go('/donor/login');
        return;
      }

      final savedName = prefs.getString(DonorAuthService.kDonorNameKey) ?? '';
      final savedPhone = prefs.getString(DonorAuthService.kDonorPhoneKey) ?? '';
      final savedGroup =
          prefs.getString(DonorAuthService.kDonorBloodGroupKey) ?? '';

      final loc = await SupabaseService().getDonorLocationPreferences(dId);
      final locCity = loc['city']?.toString() ?? '';
      final locArea = loc['area']?.toString() ?? '';
      final locRadius = (loc['travel_radius_km'] as num?)?.toDouble() ?? 10.0;
      final locAway = loc['is_away'] == true;

      final donor = await SupabaseService().getDonor(dId);
      if (donor == null && savedName.isEmpty) {
        if (mounted) {
          setState(() {
            _loadError =
                'Unable to load your verified donor profile from BloodNorms.';
            _isLoading = false;
          });
        }
        return;
      }

      final count = (donor?['donations_count'] as num?)?.toInt() ?? 0;
      final badges = await SupabaseService().getDonorBadges(
        dId,
        donationsCount: count,
      );

      String? trust;
      final rawReliability =
          donor?['reliability_score'] ?? donor?['trust_level'];
      if (rawReliability is num) {
        trust = rawReliability <= 1.0
            ? '${(rawReliability * 100).round()}%'
            : '${rawReliability.round()}%';
      }

      if (mounted) {
        setState(() {
          _name =
              donor?['full_name']?.toString() ??
              donor?['first_name']?.toString() ??
              savedName;
          _phone = donor?['phone']?.toString() ?? savedPhone;
          _bloodGroup = donor?['blood_group']?.toString() ?? savedGroup;
          _weightKg = (donor?['weight_kg'] as num?)?.toDouble() ?? 0;
          _donationsCount = count;
          _trustScore = trust;
          _healthClear = donor?['health_clear'] != false;
          _badges = badges;
          _city = donor?['city']?.toString() ?? locCity;
          _area = donor?['area']?.toString() ?? locArea;
          _travelRadiusKm =
              (donor?['travel_radius_km'] as num?)?.toDouble() ?? locRadius;
          _isAway = donor?['is_away'] == true || locAway;
          _isLoading = false;
        });
        return;
      }
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) {
        setState(() {
          _loadError =
              'Could not load profile details. Please check your connection.';
          _isLoading = false;
        });
      }
      return;
    }

    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _signOut() async {
    await DonorAuthService.clearSession(donorId: _donorId);
    if (mounted) context.go('/');
  }

  void _openLocationSettings() {
    showDonorProfileLocationSheet(
      context: context,
      donorId: _donorId ?? '',
      currentCity: _city,
      currentArea: _area,
      currentRadiusKm: _travelRadiusKm,
      currentIsAway: _isAway,
      onSaved:
          ({
            required city,
            required area,
            required travelRadiusKm,
            required isAway,
          }) {
            setState(() {
              _city = city;
              _area = area;
              _travelRadiusKm = travelRadiusKm;
              _isAway = isAway;
            });
          },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(title: 'Profile', showBackButton: false),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: BrandColors.primaryAction,
                ),
              )
            : _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: AppEmptyState(
                    icon: Iconsax.warning_2,
                    title: 'Profile Unavailable',
                    description: _loadError!,
                    actionLabel: 'Retry',
                    onAction: _loadProfile,
                  ),
                ),
              )
            : RefreshIndicator(
                color: BrandColors.primaryAction,
                onRefresh: _loadProfile,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  children: [
                    const SpeechBubble(
                      icon: Iconsax.drop,
                      text:
                          'Every donation can save up to three lives. Check your milestones and keep your availability accurate.',
                    ),
                    const SizedBox(height: 20),
                    DonorProfileHeader(
                      name: _name,
                      phone: _phone,
                      bloodGroup: _bloodGroup,
                      weightKg: _weightKg,
                      donationsCount: _donationsCount,
                      trustScore: _trustScore,
                      city: _city,
                      area: _area,
                      travelRadiusKm: _travelRadiusKm,
                      isAway: _isAway,
                      onOpenLocationSettings: _openLocationSettings,
                    ),
                    const SizedBox(height: 20),
                    DonorProfileBadgesSection(
                      badges: _badges,
                      donationsCount: _donationsCount,
                      donorName: _name,
                      bloodGroup: _bloodGroup,
                      donorId: _donorId,
                    ),
                    const SizedBox(height: 20),
                    DonorPrivacyCard(
                      healthClear: _healthClear,
                      onExportData: () => showDonorExportDialog(
                        context,
                        _name,
                        donorId: _donorId,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppPillButton(
                      label: 'Edit Name / Group / All Details',
                      icon: Iconsax.edit_2,
                      variant: AppPillButtonVariant.tonal,
                      isFullWidth: true,
                      onPressed: () async {
                        await context.push('/donor/edit');
                        if (mounted) _loadProfile();
                      },
                    ),
                    const SizedBox(height: 20),
                    AppPillButton(
                      label: 'Delete My Account',
                      icon: Iconsax.trash,
                      variant: AppPillButtonVariant.destructive,
                      isFullWidth: true,
                      onPressed: () =>
                          showDonorConfirmDeleteDialog(context, _donorId),
                    ),
                    const SizedBox(height: 12),
                    AppPillButton(
                      label: 'Sign Out',
                      icon: Iconsax.export_1,
                      variant: AppPillButtonVariant.secondary,
                      isFullWidth: true,
                      onPressed: _signOut,
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
      ),
    );
  }
}
