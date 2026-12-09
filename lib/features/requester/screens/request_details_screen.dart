// ============================================================================
// BloodNorms | request_details_screen.dart
// Patient details form screen — Thin Screen Composing Form & Validation
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/constants/app_constants.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import '../../donor/services/donor_auth_service.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/request_details_form.dart';

class RequestDetailsScreen extends StatefulWidget {
  const RequestDetailsScreen({super.key});

  @override
  State<RequestDetailsScreen> createState() => _RequestDetailsScreenState();
}

class _RequestDetailsScreenState extends State<RequestDetailsScreen> {
  final _hospitalController = TextEditingController();
  final _patientController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  bool _allowCompatible = true;
  List<String> _nearbyHospitalChips = const [];

  @override
  void initState() {
    super.initState();
    final state = globalRequestFlow.state;
    _hospitalController.text = state.hospitalName.isNotEmpty
        ? state.hospitalName
        : (state.placeLabel.isNotEmpty && !state.placeLabel.startsWith('Select')
              ? state.placeLabel.split(',').first.trim()
              : '');
    _patientController.text = state.patientFirstName;
    _phoneController.text = state.requesterPhone;
    _noteController.text = state.note;
    _allowCompatible = state.allowCompatible;
    final isCentroid =
        (state.lat - AppConstants.defaultLat).abs() < 0.001 &&
        (state.lng - AppConstants.defaultLng).abs() < 0.001;
    if (!isCentroid) {
      _loadNearbyBankNames(state.lat, state.lng);
    }
  }

  Future<void> _loadNearbyBankNames(double lat, double lng) async {
    try {
      final banks = await SupabaseService().getNearestBanks(lat: lat, lng: lng);
      if (!mounted) return;
      setState(() {
        _nearbyHospitalChips = banks.take(5).map((b) => b.name).toList();
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _hospitalController.dispose();
    _patientController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(
            fontFamily: BrandTypography.fontFamily,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: BrandColors.statusError,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  void _onContinue() {
    final hosp = _hospitalController.text.trim();
    final patient = _patientController.text.trim();
    final rawPhone = _phoneController.text.trim();
    final normalizedPhone = DonorAuthService.normalizeIndianPhone(rawPhone);

    if (hosp.length < 2) {
      _showError('Please enter the hospital name (at least 2 characters).');
      return;
    }
    if (patient.length < 2) {
      _showError('Please enter the patient\'s name (at least 2 characters).');
      return;
    }
    if (normalizedPhone == null) {
      _showError('Please enter a valid 10-digit Indian mobile number.');
      return;
    }

    final derivedArea =
        globalRequestFlow.state.placeLabel.isNotEmpty &&
            !globalRequestFlow.state.placeLabel.startsWith('Select')
        ? globalRequestFlow.state.placeLabel
        : hosp;
    globalRequestFlow.setHospitalDetails(name: hosp, area: derivedArea);
    globalRequestFlow.setPatientDetails(firstName: patient);
    globalRequestFlow.setRequesterPhone(normalizedPhone);
    globalRequestFlow.setAllowCompatible(_allowCompatible);
    globalRequestFlow.setNote(_noteController.text.trim());

    context.push('/review');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(
        title: 'Request Details',
        showBackButton: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            const RapidoStepTracker(
              currentStep: 4,
              totalSteps: 5,
              label: 'Patient & hospital details',
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const RapidoEntrance(
                      index: 0,
                      child: SpeechBubble(
                        icon: Iconsax.security_safe5,
                        text:
                            'Your contact details stay safe. They are only revealed to donors who accept your request.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    RapidoEntrance(
                      index: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Patient & Hospital',
                            style: BrandTypography.title2(
                              color: BrandColors.brandInk,
                            ),
                          ),
                          const SizedBox(height: 16),
                          RequestDetailsForm(
                            hospitalController: _hospitalController,
                            patientController: _patientController,
                            phoneController: _phoneController,
                            noteController: _noteController,
                            allowCompatible: _allowCompatible,
                            nearbyHospitals: _nearbyHospitalChips,
                            onToggleCompatible: (val) =>
                                setState(() => _allowCompatible = val),
                            onSelectHospitalChip: (hosp) =>
                                setState(() => _hospitalController.text = hosp),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: BrandColors.background,
                border: Border(
                  top: BorderSide(color: BrandColors.borderSubtle, width: 1.0),
                ),
              ),
              child: SafeArea(
                top: false,
                child: AppPillButton(
                  label: 'Continue to Review',
                  variant: AppPillButtonVariant.primary,
                  isFullWidth: true,
                  onPressed: _onContinue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
