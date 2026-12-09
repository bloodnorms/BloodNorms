// ============================================================================
// BloodNorms | donor_home_screen.dart
// Donor Home Dashboard — OTP-Verified Tab Navigator Composing Modular Views
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_nav_bar.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../../../shared/widgets/screen_header.dart';
import '../services/donor_auth_service.dart';
import '../widgets/donor_home_tab_view.dart';
import 'donor_alerts_screen.dart';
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
    _currentTabIndex = widget.initialTab.clamp(0, 2);
    _loadDonorStats();
  }

  @override
  void didUpdateWidget(covariant DonorHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      setState(() => _currentTabIndex = widget.initialTab.clamp(0, 2));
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

  String get _headerTitle {
    switch (_currentTabIndex) {
      case 1:
        return 'Emergency Alerts';
      case 2:
        return 'Donor Profile';
      default:
        return 'Donor Portal';
    }
  }

  Widget _buildDonorSubTabBar() {
    const tabs = [
      (icon: Icons.favorite_rounded, label: 'Overview'),
      (icon: Icons.notifications_rounded, label: 'Alerts'),
      (icon: Icons.person_rounded, label: 'Profile'),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: BrandColors.background,
        border: Border(
          bottom: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
        ),
      ),
      child: Row(
        children: List.generate(tabs.length, (idx) {
          final tab = tabs[idx];
          final active = _currentTabIndex == idx;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: idx < tabs.length - 1 ? 8 : 0),
              child: RapidoTapBounce(
                scaleDown: 0.96,
                borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                onTap: () => setState(() => _currentTabIndex = idx),
                child: AnimatedContainer(
                  duration: BrandColors.motionFast,
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? BrandColors.primaryTint
                        : BrandColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                    border: Border.all(
                      color: active
                          ? BrandColors.primaryBorderTint
                          : BrandColors.borderSubtle,
                      width: 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        tab.icon,
                        size: 16,
                        color: active
                            ? BrandColors.primaryAction
                            : BrandColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          tab.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BrandTypography.caption(
                            color: active
                                ? BrandColors.primaryAction
                                : BrandColors.textSecondary,
                          ).copyWith(
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: ScreenHeader(
        title: _headerTitle,
        showBackButton: true,
        trailing: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: BrandColors.primaryTint,
              borderRadius: BorderRadius.circular(BrandColors.radiusPill),
              border: Border.all(
                color: BrandColors.primaryBorderTint,
                width: 1.0,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.favorite_rounded,
                  size: 15,
                  color: BrandColors.primaryAction,
                ),
                const SizedBox(width: 4),
                Text(
                  '$_donationsCount',
                  style: BrandTypography.fieldLabel(
                    color: BrandColors.primaryDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: _isCheckingAuth
          ? const Center(
              child: CircularProgressIndicator(
                color: BrandColors.primaryAction,
              ),
            )
          : SafeArea(
              top: false,
              bottom: false,
              child: Column(
                children: [
                  _buildDonorSubTabBar(),
                  Expanded(
                    child: IndexedStack(
                      index: _currentTabIndex,
                      children: [
                        DonorHomeTabView(
                          donorName: _donorName.isNotEmpty
                              ? _donorName
                              : 'Donor',
                          donorGroup: _donorGroup.isNotEmpty
                              ? _donorGroup
                              : '--',
                          isAvailable: _isAvailable,
                          donationsCount: _donationsCount,
                          reliabilityScore: _reliabilityScore,
                          latestRequestId: _latestRequestId,
                          latestRequestHospital: _latestRequestHospital,
                          latestRequestGroup: _latestRequestGroup,
                          onToggleAvailability: (val) =>
                              _toggleAvailability(val),
                          onPauseWithDuration: (days) =>
                              _toggleAvailability(false, pauseDays: days),
                          onOpenTab: (index) => setState(
                            () => _currentTabIndex = index.clamp(0, 2),
                          ),
                          embedded: true,
                        ),
                        const DonorAlertsScreen(embedded: true),
                        const DonorProfileScreen(embedded: true),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: MainAppNavBar(
        currentIndex: 3,
        onSameTabTap: (_) {
          if (_currentTabIndex != 0) {
            setState(() => _currentTabIndex = 0);
          }
        },
      ),
    );
  }
}
