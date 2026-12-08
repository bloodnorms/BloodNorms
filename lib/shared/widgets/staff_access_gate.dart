// ============================================================================
// BloodNorms | staff_access_gate.dart
// Hides Admin Console & Blood Bank Console from normal users unless
// server-verified via WhatsApp OTP (/staff-access).
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/donor/services/donor_profile_api_client.dart';
import '../theme/brand_colors.dart';
import '../theme/brand_typography.dart';
import 'app_pill_button.dart';
import 'not_found_screen.dart';
import 'screen_header.dart';

const String _kStaffTokenKey = 'bn_staff_session_token';
const String _kStaffRoleKey = 'bn_staff_session_role';
const String _kStaffPhoneKey = 'bn_staff_session_phone';

/// Helper for clearing the persisted staff session.
class StaffAccessService {
  static Future<void> clearStaffSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kStaffTokenKey);
    await prefs.remove(_kStaffRoleKey);
    await prefs.remove(_kStaffPhoneKey);
  }
}

/// Route wrapper protecting `/admin` and `/bank`.
/// Normal visitors with no verified staff token see `NotFoundScreen` (404),
/// and the gated console widget is never built or initialized.
class StaffConsoleGuard extends StatefulWidget {
  final String requiredRole; // 'admin' or 'bank_staff'
  final Widget Function() builder;

  const StaffConsoleGuard({
    super.key,
    required this.requiredRole,
    required this.builder,
  });

  @override
  State<StaffConsoleGuard> createState() => _StaffConsoleGuardState();
}

class _StaffConsoleGuardState extends State<StaffConsoleGuard> {
  bool _checking = true;
  bool _authorized = false;

  @override
  void initState() {
    super.initState();
    _verifyAccess();
  }

  Future<void> _verifyAccess() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_kStaffTokenKey) ?? '';
      if (token.isEmpty) {
        if (mounted) {
          setState(() {
            _authorized = false;
            _checking = false;
          });
        }
        return;
      }

      final res = await DonorProfileApiClient.staffCheckSession(
        token: token,
        requiredRole: widget.requiredRole,
      );
      final ok = res.ok && res.data['authorized'] == true;
      if (!ok && res.statusCode == 401) {
        await prefs.remove(_kStaffTokenKey);
        await prefs.remove(_kStaffRoleKey);
        await prefs.remove(_kStaffPhoneKey);
      }
      if (mounted) {
        setState(() {
          _authorized = ok;
          _checking = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _authorized = false;
          _checking = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        backgroundColor: BrandColors.surfaceSoft,
        body: Center(
          child: CircularProgressIndicator(color: BrandColors.primaryAction),
        ),
      );
    }
    if (!_authorized) {
      return const NotFoundScreen();
    }
    return widget.builder();
  }
}

/// Hidden staff/admin sign-in portal (`/staff-access`), omitted from all normal user menus.
class StaffAccessPortalScreen extends StatefulWidget {
  const StaffAccessPortalScreen({super.key});

  @override
  State<StaffAccessPortalScreen> createState() => _StaffAccessPortalScreenState();
}

class _StaffAccessPortalScreenState extends State<StaffAccessPortalScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _busy = false;
  bool _otpSent = false;
  String? _unlockedRole;
  String? _errorMsg;
  String? _infoMsg;

  @override
  void initState() {
    super.initState();
    _checkExisting();
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkExisting() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_kStaffTokenKey) ?? '';
      if (token.isEmpty) return;
      final res = await DonorProfileApiClient.staffCheckSession(
        token: token,
        requiredRole: 'bank_staff',
      );
      if (!mounted) return;
      if (res.ok && res.data['authorized'] == true) {
        setState(() => _unlockedRole = res.data['role']?.toString());
      } else {
        await prefs.remove(_kStaffTokenKey);
        await prefs.remove(_kStaffRoleKey);
        await prefs.remove(_kStaffPhoneKey);
      }
    } catch (_) {}
  }

  Future<void> _sendStaffOtp() async {
    setState(() {
      _busy = true;
      _errorMsg = null;
      _infoMsg = null;
    });
    final res = await DonorProfileApiClient.staffSendOtp(_phoneCtrl.text);
    if (!mounted) return;
    if (res.ok) {
      setState(() {
        _busy = false;
        _otpSent = true;
        _infoMsg = res.data['message']?.toString() ?? 'Staff OTP sent to your WhatsApp.';
      });
    } else {
      setState(() {
        _busy = false;
        _errorMsg = res.error ?? 'Failed to request staff OTP.';
      });
    }
  }

  Future<void> _verifyStaffOtp() async {
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    final res = await DonorProfileApiClient.staffVerifyOtp(
      phone: _phoneCtrl.text,
      otp: _otpCtrl.text,
    );
    if (!mounted) return;
    if (res.ok && (res.data['token']?.toString().isNotEmpty ?? false)) {
      final token = res.data['token'].toString();
      final role = res.data['role']?.toString() ?? 'bank_staff';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kStaffTokenKey, token);
      await prefs.setString(_kStaffRoleKey, role);
      await prefs.setString(_kStaffPhoneKey, _phoneCtrl.text.trim());
      if (mounted) {
        setState(() {
          _busy = false;
          _unlockedRole = role;
          _infoMsg = 'Staff access unlocked cleanly.';
        });
      }
    } else {
      setState(() {
        _busy = false;
        _errorMsg = res.error ?? 'Verification failed.';
      });
    }
  }

  Future<void> _lockConsole() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kStaffTokenKey);
    await prefs.remove(_kStaffRoleKey);
    await prefs.remove(_kStaffPhoneKey);
    if (mounted) {
      setState(() {
        _unlockedRole = null;
        _otpSent = false;
        _otpCtrl.clear();
        _infoMsg = 'Staff access locked.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(title: 'Staff Access', showBackButton: true),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: BrandColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_errorMsg != null) ...[
                      Text(
                        _errorMsg!,
                        style: const TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                          color: BrandColors.statusError,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_infoMsg != null) ...[
                      Text(
                        _infoMsg!,
                        style: const TextStyle(
                          fontFamily: BrandTypography.fontFamily,
                          color: BrandColors.statusSuccess,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_unlockedRole != null) ...[
                      Text(
                        'Verified Role: ${_unlockedRole == 'admin' ? 'Super Admin' : 'Blood Bank Staff'}',
                        style: BrandTypography.title3(color: BrandColors.textPrimary),
                      ),
                      const SizedBox(height: 16),
                      if (_unlockedRole == 'admin') ...[
                        AppPillButton(
                          label: 'Open Super Admin Console',
                          icon: CupertinoIcons.shield_lefthalf_fill,
                          isFullWidth: true,
                          onPressed: () => context.push('/admin'),
                        ),
                        const SizedBox(height: 10),
                      ],
                      AppPillButton(
                        label: 'Open Blood Bank Console',
                        icon: CupertinoIcons.building_2_fill,
                        variant: AppPillButtonVariant.secondary,
                        isFullWidth: true,
                        onPressed: () => context.push('/bank'),
                      ),
                      const SizedBox(height: 14),
                      AppPillButton(
                        label: 'Lock & Sign Out',
                        icon: CupertinoIcons.lock_fill,
                        variant: AppPillButtonVariant.destructive,
                        isFullWidth: true,
                        onPressed: _lockConsole,
                      ),
                    ] else if (!_otpSent) ...[
                      Text(
                        'Authorized Staff Sign-In',
                        style: BrandTypography.title3(color: BrandColors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Restricted to verified BloodNorms admins and partner bank staff.',
                        style: BrandTypography.caption(color: BrandColors.textSecondary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: 'Authorized Mobile Number',
                          prefixText: '+91 ',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppPillButton(
                        label: 'Send Staff WhatsApp OTP',
                        isLoading: _busy,
                        isFullWidth: true,
                        onPressed: _busy ? null : _sendStaffOtp,
                      ),
                    ] else ...[
                      Text(
                        'Enter Staff OTP',
                        style: BrandTypography.title3(color: BrandColors.textPrimary),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _otpCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        decoration: const InputDecoration(
                          labelText: '6-Digit OTP',
                          counterText: '',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppPillButton(
                        label: 'Verify & Unlock Consoles',
                        isLoading: _busy,
                        isFullWidth: true,
                        onPressed: _busy ? null : _verifyStaffOtp,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
