// ============================================================================
// BloodNorms | donor_onboarding_screen.dart
// Clean, minimalist 8-Stage Donor Onboarding Wizard matching the reference UI
// Features circular back button, pill chips, rounded input fields, and dual action bar
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../services/donor_auth_service.dart';
import '../services/donor_onboarding_service.dart';
import '../services/donor_service.dart';
import '../widgets/onboarding_bio_blood_step.dart';
import '../widgets/onboarding_consents_step.dart';
import '../widgets/onboarding_contact_steps.dart';
import '../widgets/onboarding_health_step.dart';
import '../widgets/onboarding_location_step.dart';
import '../widgets/onboarding_success_step.dart';

class DonorOnboardingScreen extends StatefulWidget {
  const DonorOnboardingScreen({super.key});

  @override
  State<DonorOnboardingScreen> createState() => _DonorOnboardingScreenState();
}

class _DonorOnboardingScreenState extends State<DonorOnboardingScreen> {
  int _step = 0;

  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController(text: '25');
  final _weightController = TextEditingController();
  final _cityController = TextEditingController();
  final _areaController = TextEditingController();

  String _gender = 'male';
  BloodGroup? _bloodGroup = BloodGroup.oPositive;
  bool _plateletsWilling = true;
  final List<bool> _consents = [true, true, true, true, true, true];
  final List<bool> _healthClearList = List<bool>.filled(
    OnboardingHealthStep.allQuestions.length,
    true,
  );
  int _travelLimitKm = 10;
  String _selectedCity = '';
  double? _gpsLat;
  double? _gpsLng;
  bool _isDetectingGps = false;
  bool _isSubmitting = false;

  static const List<String> _stepTitles = [
    'Mobile Verification',
    'Email Registration',
    'Donor Charter & Consents',
    'Basic Profile & Weight',
    'Blood Group Selection',
    'Health Quick-Check',
    'Location & Travel Range',
    'Donor Activation',
  ];

  @override
  void dispose() {
    _phoneController.dispose();
    _emailController.dispose();
    _nameController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _cityController.dispose();
    _areaController.dispose();
    super.dispose();
  }

  Future<void> _detectGpsLocation() async {
    setState(() => _isDetectingGps = true);
    try {
      final pos = await LocationService.getCurrentPosition();
      if (pos != null && mounted) {
        _gpsLat = pos.latitude;
        _gpsLng = pos.longitude;
        final label = await LocationService.reverseGeocode(
          pos.latitude,
          pos.longitude,
        );
        if (mounted && label != null && label.isNotEmpty) {
          final parts = label
              .split(',')
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
          if (parts.length >= 2) {
            _areaController.text = parts.first;
            _cityController.text = parts.last;
            _selectedCity = parts.last;
          } else {
            _cityController.text = parts.first;
            _selectedCity = parts.first;
          }
        }
      } else if (mounted) {
        _showError(
          'Unable to read GPS right now. Please type your city and area manually.',
        );
      }
    } finally {
      if (mounted) setState(() => _isDetectingGps = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Iconsax.danger, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF181C2E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _nextStep() async {
    if (_step == 0) {
      final tail10 = DonorAuthService.extractValidIndianTail10(
        _phoneController.text,
      );
      if (tail10 == null) {
        return _showError(
          'Please enter a valid 10-digit Indian mobile number (starts with 6–9).',
        );
      }

      // Check without revealing PII; if already registered, require WhatsApp OTP sign-in.
      setState(() => _isSubmitting = true);
      final isRegistered = await DonorService().isPhoneRegistered(tail10);
      if (mounted) setState(() => _isSubmitting = false);
      if (isRegistered && mounted) {
        final verifyNow = await showIosBottomSheet<bool>(
          context: context,
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const RapidoIconBadge(
                    icon: Iconsax.security_safe5,
                    iconColor: BrandColors.primaryAction,
                    bgColor: BrandColors.primaryTint,
                    size: 40,
                    iconSize: 20,
                    radius: 12,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Number Already Registered',
                      style: BrandTypography.title2(
                        color: BrandColors.brandInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'A donor profile already exists for this mobile number. To protect your privacy, verify via WhatsApp OTP to sign in.',
                style: BrandTypography.body(color: BrandColors.textSecondary),
              ),
              const SizedBox(height: 22),
              AppPillButton(
                label: 'Verify via WhatsApp OTP',
                icon: Iconsax.send_25,
                variant: AppPillButtonVariant.primary,
                isFullWidth: true,
                height: 48,
                onPressed: () => Navigator.pop(ctx, true),
              ),
              const SizedBox(height: 10),
              AppPillButton(
                label: 'Use Another Number',
                variant: AppPillButtonVariant.secondary,
                isFullWidth: true,
                height: 46,
                onPressed: () => Navigator.pop(ctx, false),
              ),
            ],
          ),
        );
        if (verifyNow == true && mounted) {
          context.go('/donor/login?phone=$tail10');
        }
        return;
      }
    } else if (_step == 1) {
      final email = _emailController.text.trim();
      if (email.isNotEmpty && !DonorAuthService.emailRegex.hasMatch(email)) {
        return _showError(
          'Please enter a valid email address or leave it blank.',
        );
      }
    } else if (_step == 2) {
      if (_consents.any((c) => !c))
        return _showError(
          'Please review and accept all donor terms to continue.',
        );
    } else if (_step == 3) {
      final name = _nameController.text.trim();
      if (name.length < 2)
        return _showError(
          'Please enter your full legal name (at least 2 characters).',
        );
      final age = int.tryParse(_ageController.text.trim());
      if (age == null || age < 18 || age > 65) {
        return _showError(
          'Donors must be aged 18 to 65 per clinical guidelines.',
        );
      }
      final w = double.tryParse(_weightController.text.trim());
      if (w == null || w < 45 || w > 220) {
        return _showError(
          'Donors must weigh 45 to 220 kg per clinical guidelines.',
        );
      }
    } else if (_step == 4) {
      if (_bloodGroup == null)
        return _showError('Please select your blood group.');
    } else if (_step == 6) {
      final chosenCity = _cityController.text.trim().isNotEmpty
          ? _cityController.text.trim()
          : _selectedCity.trim();
      if (chosenCity.isEmpty)
        return _showError('Please enter your city or tap Use GPS.');
      _selectedCity = chosenCity;
    }

    if (_step < 7) {
      if (_step == 6) {
        setState(() => _isSubmitting = true);
        final visibleQs = OnboardingHealthStep.questionsForGender(_gender);
        final isHealthClear = visibleQs.every(
          (q) => _healthClearList[q.storageIndex],
        );
        final parsedAge = int.tryParse(_ageController.text.trim()) ?? 25;
        final savedId = await DonorOnboardingService.registerAndPersist(
          fullName: _nameController.text,
          phone: _phoneController.text,
          email: _emailController.text.trim(),
          gender: _gender,
          age: parsedAge,
          bloodGroup: _bloodGroup ?? BloodGroup.oPositive,
          plateletsOk: _plateletsWilling,
          healthClear: isHealthClear,
          healthAnswers: {
            for (final q in visibleQs)
              'q_${q.storageIndex + 1}_clear': _healthClearList[q.storageIndex],
            'gender': _gender,
          },
          consentsAccepted: _consents.every((c) => c),
          weightKg: double.tryParse(_weightController.text.trim()) ?? 65.0,
          city: _selectedCity,
          area: _areaController.text,
          travelLimitKm: _travelLimitKm,
          lat: _gpsLat,
          lng: _gpsLng,
        );
        if (mounted) setState(() => _isSubmitting = false);
        if (savedId == null || savedId.isEmpty) {
          if (mounted) {
            _showError(
              'Could not verify location coordinates or save profile. Tap "Use GPS" or check your city name and connection.',
            );
          }
          return;
        }
      }
      if (mounted) setState(() => _step++);
    } else {
      context.go('/donor');
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_step + 1) / 8;

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Container(
          color: BrandColors.background,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                  onTap: () {
                    if (_step > 0) {
                      setState(() => _step--);
                    } else if (context.canPop()) {
                      context.pop();
                    } else {
                      context.go('/');
                    }
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: BrandColors.surfaceSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: BrandColors.borderSubtle),
                      ),
                      child: const Icon(
                        Iconsax.arrow_left_2,
                        size: 18,
                        color: BrandColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    _stepTitles[_step],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BrandTypography.title(
                      color: BrandColors.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: BrandColors.primaryTint,
                    borderRadius: BorderRadius.circular(BrandColors.radiusPill),
                    border: Border.all(color: BrandColors.primaryBorderTint),
                  ),
                  child: Text(
                    '${_step + 1}/8',
                    style: BrandTypography.label(
                      color: BrandColors.primaryDark,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: BrandColors.surfaceMuted,
              valueColor: const AlwaysStoppedAnimation<Color>(
                BrandColors.primaryAction,
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 20,
                    ),
                    child: _buildCurrentStep(),
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: BrandColors.background,
                border: Border(
                  top: BorderSide(color: BrandColors.borderSubtle, width: 0.75),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Row(
                      children: [
                        Expanded(
                          child: AppPillButton(
                            label: _step > 0 ? 'Back' : 'Cancel',
                            variant: AppPillButtonVariant.secondary,
                            height: 48,
                            onPressed: _isSubmitting
                                ? null
                                : () {
                                    if (_step > 0) {
                                      setState(() => _step--);
                                    } else if (context.canPop()) {
                                      context.pop();
                                    } else {
                                      context.go('/');
                                    }
                                  },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppPillButton(
                            label: _step == 7 ? 'Open Portal' : 'Continue',
                            height: 48,
                            isLoading: _isSubmitting,
                            onPressed: _isSubmitting ? null : _nextStep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_step) {
      case 0:
        return OnboardingPhoneStep(controller: _phoneController);
      case 1:
        return OnboardingEmailStep(controller: _emailController);
      case 2:
        return OnboardingConsentsStep(
          consents: _consents,
          onConsentChanged: (i, v) => setState(() => _consents[i] = v),
        );
      case 3:
        return OnboardingBioStep(
          nameController: _nameController,
          ageController: _ageController,
          weightController: _weightController,
          gender: _gender,
          onGenderChanged: (g) => setState(() => _gender = g),
        );
      case 4:
        return OnboardingBloodStep(
          bloodGroup: _bloodGroup,
          plateletsWilling: _plateletsWilling,
          onBloodGroupSelected: (bg) => setState(() => _bloodGroup = bg),
          onPlateletsChanged: (v) => setState(() => _plateletsWilling = v),
        );
      case 5:
        return OnboardingHealthStep(
          gender: _gender,
          healthClearList: _healthClearList,
          onToggleItem: (storageIdx, isClear) {
            setState(() {
              _healthClearList[storageIdx] = isClear;
            });
          },
          onConfirmAllClear: () {
            setState(() {
              for (int i = 0; i < _healthClearList.length; i++) {
                _healthClearList[i] = true;
              }
            });
            _nextStep();
          },
        );
      case 6:
        return OnboardingLocationStep(
          cityController: _cityController,
          areaController: _areaController,
          travelLimitKm: _travelLimitKm,
          isDetectingGps: _isDetectingGps,
          onDetectGps: _detectGpsLocation,
          onCityChanged: (c) => setState(() => _selectedCity = c),
          onTravelLimitChanged: (km) => setState(() => _travelLimitKm = km),
        );
      case 7:
      default:
        return OnboardingSuccessStep(
          bloodGroup: _bloodGroup?.label,
          city: _selectedCity.isNotEmpty ? _selectedCity : 'India',
          travelLimitKm: _travelLimitKm,
        );
    }
  }
}
