// ============================================================================
// BloodNorms | donor_home_screen.dart
// Donor Home Dashboard — OTP-Verified Tab Navigator Composing Modular Views
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/widgets/app_nav_bar.dart';
import '../services/donor_auth_service.dart';
import '../widgets/donor_home_tab_view.dart';
import 'donor_alerts_screen.dart';
import 'donor_camps_screen.dart';
import 'donor_profile_screen.dart';

class DonorHomeScreen extends StatefulWidget {
  final int initialTab;
  final String? donorId;
  const DonorHomeScreen({super.key, this.initialTab = 0, this.donorId});

  @override
  State<DonorHomeScreen> createState() => _DonorHomeScreenState();
}

class _DonorHomeScreenState extends State<DonorHomeScreen> {
  late int _currentTabIndex;
  bool _isCheckingAuth = true;
  bool _isAvailable = true;
  int _donationsCount = 0;
  int? _reliabilityScore;
  String? _donorId;
  String _donorName = '';
  String _donorGroup = '';
  String? _latestRequestId;
  String? _latestRequestHospital;
  String? _latestRequestGroup;

  @override
  void initState() {
    super.initState();
    _currentTabIndex = widget.initialTab;
    _loadDonorStats();
  }

  @override
  void didUpdateWidget(covariant DonorHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      setState(() => _currentTabIndex = widget.initialTab);
    }
  }

  Future<void> _loadDonorStats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isAuthed = await DonorAuthService.isAuthenticated();
      final storedId =
          prefs.getString(DonorAuthService.kDonorIdKey)?.trim() ?? '';
      final incomingId = widget.donorId?.trim() ?? '';

      // Security: Never allow URL ?donorId= without an active OTP-verified session matching that donor.
      if (!isAuthed ||
          storedId.isEmpty ||
          (incomingId.isNotEmpty && incomingId != storedId)) {
        if (mounted) {
          context.go('/donor/login');
        }
        return;
      }

      _donorId = storedId;
      final savedName = prefs.getString(DonorAuthService.kDonorNameKey) ?? '';
      final savedGroup =
          prefs.getString(DonorAuthService.kDonorBloodGroupKey) ?? '';
      String? donorPhone = prefs.getString(DonorAuthService.kDonorPhoneKey);

      if (mounted) {
        setState(() {
          _donorName = savedName;
          _donorGroup = savedGroup;
          _isCheckingAuth = false;
        });
      }

      final donorData = await SupabaseService().getDonor(storedId);
      if (donorData != null && mounted) {
        final realName =
            (donorData['full_name'] ?? donorData['first_name'] ?? savedName)
                .toString();
        final realPhone = (donorData['phone'] ?? '').toString();
        final waPhone = (donorData['whatsapp_number'] ?? '').toString();
        if (realPhone.isNotEmpty) {
          donorPhone = realPhone;
        } else if (waPhone.isNotEmpty) {
          donorPhone = waPhone;
        }
        final realGroup = (donorData['blood_group'] ?? savedGroup).toString();
        await prefs.setString(DonorAuthService.kDonorNameKey, realName);
        if (realPhone.isNotEmpty) {
          await prefs.setString(DonorAuthService.kDonorPhoneKey, realPhone);
        }
        if (realGroup.isNotEmpty) {
          await prefs.setString(
            DonorAuthService.kDonorBloodGroupKey,
            realGroup,
          );
        }

        final reliabilityRaw =
            donorData['reliability_score'] ?? donorData['trust_level'];
        setState(() {
          _donorName = realName;
          _donorGroup = realGroup;
          _isAvailable =
              (donorData['state'] != 'paused' && donorData['is_away'] != true);
          _donationsCount =
              (donorData['donations_count'] as num?)?.toInt() ?? 0;
          _reliabilityScore = (reliabilityRaw as num?)?.toInt();
        });
      }

      final alerts = await SupabaseService().getDonorAlerts(
        bloodGroup: _donorGroup,
        donorId: _donorId,
        excludePhone: donorPhone,
      );
      if (alerts.isNotEmpty && mounted) {
        final first = alerts.first;
        setState(() {
          _latestRequestId = first.id;
          _latestRequestHospital = first.hospitalName;
          _latestRequestGroup = first.bloodGroup;
        });
      }
    } catch (e) {
      debugPrint('Error loading donor stats: $e');
    }
    if (mounted && _isCheckingAuth) {
      setState(() => _isCheckingAuth = false);
    }
  }

  Future<void> _toggleAvailability(bool val, {int? pauseDays}) async {
    final prev = _isAvailable;
    setState(() => _isAvailable = val);
    bool updated = false;
    if (_donorId != null && _donorId!.isNotEmpty) {
      updated = await SupabaseService().updateDonorState(
        _donorId!,
        val ? 'active' : 'paused',
        pauseDays: val ? null : pauseDays,
      );
    }
    if (!mounted) return;
    if (!updated) {
      setState(() => _isAvailable = prev);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not update availability in database. Please check connection.',
          ),
          backgroundColor: BrandColors.statusError,
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          val
              ? 'Alerts active. Thank you for staying ready to save lives.'
              : 'Alerts paused. You can resume anytime here or via WhatsApp.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      body: _isCheckingAuth
          ? const Center(
              child: CircularProgressIndicator(
                color: BrandColors.primaryAction,
              ),
            )
          : IndexedStack(
              index: _currentTabIndex,
              children: [
                DonorHomeTabView(
                  donorName: _donorName.isNotEmpty ? _donorName : 'Donor',
                  donorGroup: _donorGroup.isNotEmpty ? _donorGroup : '--',
                  isAvailable: _isAvailable,
                  donationsCount: _donationsCount,
                  reliabilityScore: _reliabilityScore,
                  latestRequestId: _latestRequestId,
                  latestRequestHospital: _latestRequestHospital,
                  latestRequestGroup: _latestRequestGroup,
                  onToggleAvailability: (val) => _toggleAvailability(val),
                  onPauseWithDuration: (days) =>
                      _toggleAvailability(false, pauseDays: days),
                  onOpenTab: (index) =>
                      setState(() => _currentTabIndex = index),
                ),
                const DonorAlertsScreen(),
                const DonorCampsScreen(),
                const DonorProfileScreen(),
              ],
            ),
      bottomNavigationBar: AppNavBar(
        currentIndex: _currentTabIndex,
        onTap: (index) => setState(() => _currentTabIndex = index),
        items: const [
          AppNavItem(
            icon: Icons.home_rounded,
            activeIcon: Icons.home_rounded,
            label: 'Home',
          ),
          AppNavItem(
            icon: Icons.notifications_rounded,
            activeIcon: Icons.notifications_rounded,
            label: 'Alerts',
          ),
          AppNavItem(
            icon: Icons.calendar_month_rounded,
            activeIcon: Icons.calendar_month_rounded,
            label: 'Camps',
          ),
          AppNavItem(
            icon: Icons.person_rounded,
            activeIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
