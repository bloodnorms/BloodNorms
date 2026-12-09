// ============================================================================
// BloodNorms | lib/features/donor/screens/donor_login_screen.dart
// WhatsApp 6-Digit OTP Authentication Gate for Donor Portal (/donor/login)
// Prevents unauthenticated phone/ID takeover of donor accounts.
// ============================================================================

import 'dart:async';
import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_nav_bar.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../../../shared/widgets/screen_header.dart';
import '../services/donor_auth_service.dart';
import '../services/donor_profile_api_client.dart';

class DonorLoginScreen extends StatefulWidget {
  final String? initialPhone;
  const DonorLoginScreen({super.key, this.initialPhone});

  @override
  State<DonorLoginScreen> createState() => _DonorLoginScreenState();
}

class _DonorLoginScreenState extends State<DonorLoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _busy = false;
  bool _otpSent = false;
  bool _needsRegistration = false;
  bool _windowClosed = false;
  int _resendSecondsLeft = 0;
  Timer? _resendTimer;
  String? _maskedPhone;
  String? _errorMsg;
  String? _infoMsg;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialPhone?.trim() ?? '';
    if (initial.isNotEmpty) {
      final tail10 = DonorAuthService.extractValidIndianTail10(initial);
      _phoneCtrl.text = tail10 ?? initial;
      if (tail10 != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _sendOtp());
      }
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSecondsLeft = 25);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSecondsLeft <= 1) {
        timer.cancel();
        setState(() => _resendSecondsLeft = 0);
      } else {
        setState(() => _resendSecondsLeft--);
      }
    });
  }

  Future<void> _sendOtp() async {
    final tail10 = DonorAuthService.extractValidIndianTail10(_phoneCtrl.text);
    if (tail10 == null) {
      setState(() {
        _errorMsg =
            'Please enter a valid 10-digit Indian mobile number (starts with 6-9).';
        _infoMsg = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _errorMsg = null;
      _infoMsg = null;
      _needsRegistration = false;
      _windowClosed = false;
    });

    final res = await DonorProfileApiClient.sendOtp(tail10);
    if (!mounted) return;

    if (!res.ok) {
      setState(() {
        _busy = false;
        _needsRegistration = res.statusCode == 404;
        _windowClosed = res.code == 'whatsapp_window_closed';
        _errorMsg = res.error ?? 'Could not send OTP right now.';
      });
      return;
    }

    setState(() {
      _busy = false;
      _otpSent = true;
      _otpCtrl.clear();
      _maskedPhone =
          res.data['maskedPhone']?.toString() ??
          '+91••••${tail10.substring(6)}';
      _infoMsg = 'A 6-digit OTP was sent to your WhatsApp ($_maskedPhone).';
    });
    _startResendCooldown();
  }

  Future<void> _verifyOtp() async {
    final tail10 = DonorAuthService.extractValidIndianTail10(_phoneCtrl.text);
    final otp = _otpCtrl.text.trim();
    if (tail10 == null) {
      setState(() => _errorMsg = 'Enter a valid 10-digit mobile number.');
      return;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(otp)) {
      setState(() => _errorMsg = 'Enter the exact 6-digit OTP from WhatsApp.');
      return;
    }

    setState(() {
      _busy = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    final res = await DonorProfileApiClient.verifyOtp(phone: tail10, otp: otp);
    if (!mounted) return;

    if (!res.ok) {
      setState(() {
        _busy = false;
        _errorMsg = res.error ?? 'Invalid or expired OTP.';
      });
      return;
    }

    final donor = (res.data['donor'] as Map?)?.cast<String, dynamic>() ?? {};
    final donorId = donor['id']?.toString() ?? '';
    if (donorId.isEmpty) {
      setState(() {
        _busy = false;
        _errorMsg = 'Verified response did not include a donor account ID.';
      });
      return;
    }

    await DonorAuthService.saveVerifiedSession(
      donorId: donorId,
      fullName: (donor['full_name'] ?? donor['first_name'] ?? 'Donor')
          .toString(),
      phone: (donor['phone'] ?? '+91$tail10').toString(),
      bloodGroup: (donor['blood_group'] ?? 'O+').toString(),
      editToken: res.data['token']?.toString(),
      city: donor['city']?.toString(),
      area: donor['area']?.toString(),
      travelRadiusKm: (donor['travel_radius_km'] as num?)?.toDouble(),
      isAway: donor['is_away'] == true,
    );

    if (mounted) {
      context.go('/donor');
    }
  }

  Future<void> _openWhatsAppWindow() async {
    final uri = Uri.parse(
      'https://wa.me/${AppConstants.supportPhone}?text=${Uri.encodeComponent('Hi BloodNorms, verify my donor account')}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(
        title: 'Donor Sign In',
        showBackButton: true,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RapidoEntrance(
                    index: 0,
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: BrandColors.background,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusCard,
                        ),
                        border: Border.all(color: BrandColors.borderSubtle),
                      boxShadow: BrandColors.shadowSubtle,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: BrandColors.primaryTint,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: BrandColors.primaryBorderTint,
                                ),
                              ),
                              child: const Icon(
                                Iconsax.security_safe5,
                                color: BrandColors.primaryAction,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Verified Donor Access',
                                    style: BrandTypography.title(
                                      color: BrandColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Protected by 6-digit WhatsApp OTP verification',
                                    style: BrandTypography.label(
                                      color: BrandColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        if (_errorMsg != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: BrandColors.statusErrorTint,
                              borderRadius: BorderRadius.circular(
                                BrandColors.radiusInput,
                              ),
                              border: Border.all(
                                color: BrandColors.primaryBorderTint,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Iconsax.danger,
                                  color: BrandColors.statusError,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _errorMsg!,
                                    style: BrandTypography.body(
                                      color: BrandColors.primaryDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (_infoMsg != null) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: BrandColors.statusSuccessTint,
                              borderRadius: BorderRadius.circular(
                                BrandColors.radiusInput,
                              ),
                              border: Border.all(
                                color: BrandColors.statusSuccess.withValues(
                                  alpha: 0.25,
                                ),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Iconsax.shield_tick5,
                                  color: BrandColors.statusSuccess,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _infoMsg!,
                                    style: BrandTypography.body(
                                      color: BrandColors.statusSuccess,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (!_otpSent) ...[
                          Text(
                            'Registered Mobile Number',
                            style: BrandTypography.fieldLabel(
                              color: BrandColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(12),
                            ],
                            decoration: const InputDecoration(
                              hintText: '10-digit mobile number',
                              prefixText: '+91  ',
                              prefixIcon: Icon(Iconsax.call),
                            ),
                          ),
                          const SizedBox(height: 18),
                          AppPillButton(
                            label: 'Send WhatsApp OTP',
                            icon: Iconsax.send_2,
                            isFullWidth: true,
                            isLoading: _busy,
                            onPressed: _busy ? null : _sendOtp,
                          ),
                          if (_windowClosed) ...[
                            const SizedBox(height: 10),
                            AppPillButton(
                              label: 'Message BloodNorms on WhatsApp',
                              icon: Iconsax.message_25,
                              variant: AppPillButtonVariant.tonal,
                              isFullWidth: true,
                              onPressed: _openWhatsAppWindow,
                            ),
                          ],
                          if (_needsRegistration) ...[
                            const SizedBox(height: 10),
                            AppPillButton(
                              label: 'Register as a New Donor',
                              icon: Iconsax.user_add5,
                              variant: AppPillButtonVariant.tonal,
                              isFullWidth: true,
                              onPressed: () =>
                                  context.push('/donor/onboarding'),
                            ),
                          ],
                        ] else ...[
                          Text(
                            '6-Digit WhatsApp Code',
                            style: BrandTypography.fieldLabel(
                              color: BrandColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _otpCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            decoration: const InputDecoration(
                              hintText: 'Enter 6 digits',
                              prefixIcon: Icon(Iconsax.hashtag),
                            ),
                          ),
                          const SizedBox(height: 18),
                          AppPillButton(
                            label: 'Verify & Open Donor Portal',
                            icon: Iconsax.tick_circle,
                            isFullWidth: true,
                            isLoading: _busy,
                            onPressed: _busy ? null : _verifyOtp,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: _busy
                                    ? null
                                    : () {
                                        _resendTimer?.cancel();
                                        setState(() {
                                          _otpSent = false;
                                          _resendSecondsLeft = 0;
                                          _otpCtrl.clear();
                                          _errorMsg = null;
                                          _infoMsg = null;
                                        });
                                      },
                                child: const Text('Change Number'),
                              ),
                              TextButton(
                                onPressed: (_busy || _resendSecondsLeft > 0)
                                    ? null
                                    : _sendOtp,
                                child: Text(
                                  _resendSecondsLeft > 0
                                      ? 'Resend in ${_resendSecondsLeft}s'
                                      : 'Resend OTP',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  RapidoEntrance(
                    index: 1,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: BrandColors.background,
                        borderRadius: BorderRadius.circular(
                          BrandColors.radiusCard,
                        ),
                        border: Border.all(color: BrandColors.borderSubtle),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'New to BloodNorms?',
                            style: BrandTypography.fieldLabel(
                              color: BrandColors.brandInk,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Join as a voluntary blood donor in under 2 minutes.',
                            style: BrandTypography.label(
                              color: BrandColors.textSecondary,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          AppPillButton(
                            label: 'Become a Donor',
                            icon: Iconsax.heart5,
                            variant: AppPillButtonVariant.secondary,
                            isFullWidth: true,
                            onPressed: () => context.push('/donor/onboarding'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: const MainAppNavBar(currentIndex: 3),
    );
  }
}
