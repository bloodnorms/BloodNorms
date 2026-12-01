// ============================================================================
// BloodNorms | donor_onboarding_screen.dart
// Clean, minimalist 8-Stage Donor Onboarding Wizard matching the reference UI
// Features circular back button, pill chips, rounded input fields, and dual action bar
// ============================================================================

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../../shared/constants/blood_groups.dart';
import '../../../shared/services/location_service.dart';
import '../../../shared/services/supabase_service.dart';
import '../services/donor_onboarding_service.dart';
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
  final List<bool> _healthClearList =
      List<bool>.filled(OnboardingHealthStep.allQuestions.length, true);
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
        final label = await LocationService.reverseGeocode(pos.latitude, pos.longitude);
        if (mounted && label != null && label.isNotEmpty) {
          final parts = label.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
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
        _showError('Unable to read GPS right now. Please type your city and area manually.');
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
            const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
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
      final phone = _phoneController.text.replaceAll(RegExp(r'[^0-9+]'), '');
      if (phone.length < 10) return _showError('Please enter a valid 10-digit mobile number.');

      // If donor already registered (via WhatsApp, Call AI, or earlier), let them open their portal directly!
      setState(() => _isSubmitting = true);
      final existing = await SupabaseService().findDonorByPhone(phone);
      if (mounted) setState(() => _isSubmitting = false);
      if (existing != null && mounted) {
        final useExisting = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: Colors.white,
            title: const Text('Existing Donor Found', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            content: Text(
              'Welcome back, ${existing['full_name'] ?? existing['first_name'] ?? 'Hero'} (${existing['blood_group'] ?? ''})! Your mobile number is already registered. Open your Donor Portal right now?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Register New'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF181C2E), foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Open Donor Portal'),
              ),
            ],
          ),
        );
        if (useExisting == true && mounted) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('current_donor_id', existing['id'].toString());
          await prefs.setString(
            'current_donor_name',
            (existing['full_name'] ?? existing['first_name'] ?? 'Donor').toString(),
          );
          await prefs.setString('current_donor_phone', (existing['phone'] ?? phone).toString());
          await prefs.setString('current_donor_blood_group', (existing['blood_group'] ?? 'O+').toString());
          if (mounted) context.go('/donor');
          return;
        }
      }
    } else if (_step == 2) {
      if (_consents.any((c) => !c)) return _showError('Please review and accept all donor terms to continue.');
    } else if (_step == 3) {
      if (_nameController.text.trim().isEmpty) return _showError('Please enter your full legal name.');
      final age = int.tryParse(_ageController.text.trim());
      if (age == null || age < 18 || age > 65) {
        return _showError('Donors must be aged 18 to 65 per clinical guidelines.');
      }
      final w = double.tryParse(_weightController.text.trim());
      if (w == null || w < 45) return _showError('Donors must weigh at least 45 kg per clinical guidelines.');
    } else if (_step == 4) {
      if (_bloodGroup == null) return _showError('Please select your blood group.');
    } else if (_step == 6) {
      final chosenCity = _cityController.text.trim().isNotEmpty ? _cityController.text.trim() : _selectedCity.trim();
      if (chosenCity.isEmpty) return _showError('Please enter your city or tap Use GPS.');
      _selectedCity = chosenCity;
    }

    if (_step < 7) {
      if (_step == 6) {
        setState(() => _isSubmitting = true);
        final visibleQs = OnboardingHealthStep.questionsForGender(_gender);
        final isHealthClear = visibleQs.every((q) => _healthClearList[q.storageIndex]);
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
            for (final q in visibleQs) 'q_${q.storageIndex + 1}_clear': _healthClearList[q.storageIndex],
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
          if (mounted) _showError('Could not save your donor profile to Supabase. Please check your internet connection and retry.');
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
      backgroundColor: const Color(0xFFF7F8FA),
      // Clean Top Bar matching Screenshot 2 (Circular back button, bold centered title, trailing step info)
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Circular back button matching Screenshot 2
                GestureDetector(
                  onTap: () {
                    if (_step > 0) {
                      setState(() => _step--);
                    } else {
                      context.pop();
                    }
                  },
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F3F5),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: Color(0xFF181C2E),
                    ),
                  ),
                ),
                // Centered bold title
                Text(
                  _stepTitles[_step],
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF181C2E),
                  ),
                ),
                // Step counter pill / label
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F3F5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_step + 1}/8',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF181C2E),
                    ),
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
            // Clean Progress Indicator
            LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: const Color(0xFFE9ECEF),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00BA66)),
            ),
            // Centered Scrollable Step Content (Max width 560dp)
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                    child: _buildCurrentStep(),
                  ),
                ),
              ),
            ),
            // Sticky Dual Action Footer matching Screenshot 2 (Cancel & Apply buttons side-by-side)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFEEEEEE), width: 1.0),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Row(
                      children: [
                        // Left "Cancel" / "Back" button matching Screenshot 2
                        Expanded(
                          child: SizedBox(
                            height: 52,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF181C2E),
                                side: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _isSubmitting
                                  ? null
                                  : () {
                                      if (_step > 0) {
                                        setState(() => _step--);
                                      } else {
                                        context.pop();
                                      }
                                    },
                              child: Text(
                                _step > 0 ? 'Back' : 'Cancel',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Right "Apply" / "Continue" solid dark button matching Screenshot 2
                        Expanded(
                          child: SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF181C2E),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _isSubmitting ? null : _nextStep,
                              child: _isSubmitting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _step == 7 ? 'Done' : 'Continue',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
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
