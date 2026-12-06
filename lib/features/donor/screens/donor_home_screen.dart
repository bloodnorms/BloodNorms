// ============================================================================
// BloodNorms | donor_home_screen.dart
// Donor Home Dashboard — Tab Navigator Composing Modular Views
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/widgets/app_nav_bar.dart';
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
  bool _isResolvingLink = false;
  bool _isAvailable = true;
  int _donationsCount = 0;
  String? _donorId;
  String _donorName = 'Donor';
  String _donorGroup = 'O+';
  String? _latestRequestId;
  String? _latestRequestHospital;
  String? _latestRequestGroup;

  @override
  void initState() {
    super.initState();
    _currentTabIndex = widget.initialTab;
    _isResolvingLink = widget.donorId != null && widget.donorId!.trim().isNotEmpty;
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
      final incomingId = widget.donorId?.trim();
      if (incomingId != null && incomingId.isNotEmpty) {
        await prefs.setString('current_donor_id', incomingId);
        if (mounted) setState(() => _isResolvingLink = false);
      }
      final dId = (incomingId != null && incomingId.isNotEmpty)
          ? incomingId
          : prefs.getString('current_donor_id');
      _donorId = dId;

      if (dId == null || dId.isEmpty) {
        if (mounted) {
          context.go('/donor/onboarding');
        }
        return;
      }

      final savedName = prefs.getString('current_donor_name') ?? 'Donor';
      final savedGroup = prefs.getString('current_donor_blood_group') ?? 'O+';
      String? donorPhone = prefs.getString('current_donor_phone');
      if (mounted) {
        setState(() {
          _donorName = savedName;
          _donorGroup = savedGroup;
        });
      }

      final donorData = await SupabaseService().getDonor(dId);
      if (donorData != null && mounted) {
        final realName = (donorData['full_name'] ?? donorData['first_name'] ?? savedName).toString();
        final realPhone = (donorData['phone'] ?? '').toString();
        final waPhone = (donorData['whatsapp_number'] ?? '').toString();
        if (realPhone.isNotEmpty) {
          donorPhone = realPhone;
        } else if (waPhone.isNotEmpty) {
          donorPhone = waPhone;
        }
        final realGroup = (donorData['blood_group'] ?? savedGroup).toString();
        await prefs.setString('current_donor_name', realName);
        if (realPhone.isNotEmpty) await prefs.setString('current_donor_phone', realPhone);
        await prefs.setString('current_donor_blood_group', realGroup);
        setState(() {
          _donorName = realName;
          _donorGroup = realGroup;
          _isAvailable = (donorData['state'] != 'paused' && donorData['is_away'] != true);
          _donationsCount =
              (donorData['donations_count'] as num?)?.toInt() ?? 0;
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
    if (mounted) setState(() => _isResolvingLink = false);
  }

  Future<void> _toggleAvailability(bool val, {int? pauseDays}) async {
    setState(() => _isAvailable = val);
    if (_donorId != null) {
      await SupabaseService().updateDonorState(
        _donorId!,
        val ? 'active' : 'paused',
        pauseDays: val ? null : pauseDays,
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          val
              ? 'Alerts active! Thank you for staying on standby to save a life.'
              : 'Alerts paused — remember, 1 donation can save up to 3 lives! Resume anytime on WhatsApp or here.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      body: _isResolvingLink
          ? const Center(child: CircularProgressIndicator(color: BrandColors.primaryAction))
          : IndexedStack(
        index: _currentTabIndex,
        children: [
          DonorHomeTabView(
            donorName: _donorName,
            donorGroup: _donorGroup,
            isAvailable: _isAvailable,
            donationsCount: _donationsCount,
            latestRequestId: _latestRequestId,
            latestRequestHospital: _latestRequestHospital,
            latestRequestGroup: _latestRequestGroup,
            onToggleAvailability: (val) => _toggleAvailability(val),
            onPauseWithDuration: (days) => _toggleAvailability(false, pauseDays: days),
            onOpenTab: (index) => setState(() => _currentTabIndex = index),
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
            label: 'Home',
          ),
          AppNavItem(
            icon: Icons.notifications_rounded,
            label: 'Alerts',
          ),
          AppNavItem(
            icon: Icons.calendar_month_rounded,
            label: 'Camps',
          ),
          AppNavItem(
            icon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
