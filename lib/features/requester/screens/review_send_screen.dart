// ============================================================================
// BloodNorms | review_send_screen.dart
// Review & Send screen — Thin Screen Composing Summary Card & Send CTA
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/rapido_motion.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import '../providers/request_flow_provider.dart';
import '../widgets/review_summary_card.dart';

class ReviewSendScreen extends StatefulWidget {
  const ReviewSendScreen({super.key});

  @override
  State<ReviewSendScreen> createState() => _ReviewSendScreenState();
}

class _ReviewSendScreenState extends State<ReviewSendScreen> {
  bool _isSending = false;

  Future<void> _onTapSendAlert() async {
    final state = globalRequestFlow.state;

    if (state.hospitalName.isEmpty ||
        state.patientFirstName.isEmpty ||
        state.requesterPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter all required patient and hospital details first.',
          ),
          backgroundColor: BrandColors.statusError,
        ),
      );
      context.pop();
      return;
    }

    final confirmed = await _showGenuineEmergencyDialog(state);
    if (!mounted) return;
    if (confirmed != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Request cancelled — no volunteer donors were contacted.',
          ),
          backgroundColor: BrandColors.textPrimary,
        ),
      );
      return;
    }

    await _executeSendAlert(state);
  }

  Future<bool?> _showGenuineEmergencyDialog(RequestFlowState state) {
    final bg = state.bloodGroup?.label ?? 'O+';
    final hosp = state.hospitalName.isNotEmpty
        ? state.hospitalName
        : state.placeLabel;
    final unitWord = state.units == 1 ? 'Unit' : 'Units';

    return showIosBottomSheet<bool>(
      context: context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const RapidoIconBadge(
                icon: Iconsax.warning_25,
                iconColor: BrandColors.statusError,
                bgColor: BrandColors.statusErrorTint,
                size: 38,
                iconSize: 20,
                radius: 10,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Confirm Real Emergency',
                  style: BrandTypography.title2(color: BrandColors.statusError),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: BrandColors.surfaceSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BrandColors.borderSubtle),
            ),
            child: Text(
              '$bg • ${state.units} $unitWord • $hosp\nPatient: ${state.patientFirstName}',
              style: const TextStyle(
                fontFamily: BrandTypography.fontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: BrandColors.brandInk,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BrandColors.statusErrorTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: BrandColors.statusError.withValues(alpha: 0.3),
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'REAL DONORS WILL BE ALERTED NOW',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    color: BrandColors.statusError,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Proceeding immediately sends live WhatsApp messages and automated AI phone calls to nearby volunteer donors.\n\n'
                  'If you are only testing or checking how this app works, PLEASE STOP NOW. '
                  'BloodNorms is strictly for genuine medical emergencies — triggering fake or test alerts without real patient need misuses critical emergency systems and may lead to strict legal action under Indian Government laws, cyber-cell reporting with your number & logs, and permanent blocking.',
                  style: TextStyle(
                    fontFamily: BrandTypography.fontFamily,
                    fontSize: 13,
                    height: 1.45,
                    color: BrandColors.brandInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          AppPillButton(
            label: 'Yes, Genuine Emergency — Send',
            icon: Iconsax.flash_15,
            variant: AppPillButtonVariant.primary,
            isFullWidth: true,
            height: 48,
            onPressed: () => Navigator.pop(ctx, true),
          ),
          const SizedBox(height: 10),
          AppPillButton(
            label: 'Stop — Only Testing',
            icon: Iconsax.people,
            variant: AppPillButtonVariant.secondary,
            isFullWidth: true,
            height: 46,
            onPressed: () => Navigator.pop(ctx, false),
          ),
        ],
      ),
    );
  }

  Future<void> _executeSendAlert(RequestFlowState state) async {
    setState(() => _isSending = true);

    try {
      final reqId = await SupabaseService().createRequest(
        bloodGroup: state.bloodGroup?.label ?? 'O+',
        component: state.component.code,
        unitsNeeded: state.units,
        urgency: state.urgency.code,
        hospitalName: state.hospitalName,
        hospitalArea: state.hospitalArea.isNotEmpty
            ? state.hospitalArea
            : state.placeLabel,
        lat: state.lat,
        lng: state.lng,
        requesterName: state.requesterName.isNotEmpty
            ? state.requesterName
            : state.patientFirstName,
        requesterPhone: state.requesterPhone,
        patientFirstName: state.patientFirstName,
        allowCompatible: state.allowCompatible,
        note: state.note,
      );

      globalRequestFlow.setActiveRequestId(reqId);
      if (mounted) {
        context.go('/live/$reqId');
      }
    } catch (e) {
      if (mounted) {
        showIosBottomSheet(
          context: context,
          builder: (ctx) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const RapidoIconBadge(
                    icon: Iconsax.danger5,
                    iconColor: BrandColors.statusError,
                    bgColor: BrandColors.statusErrorTint,
                    size: 40,
                    iconSize: 20,
                    radius: 12,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Broadcast Error',
                      style: BrandTypography.title2(
                        color: BrandColors.statusError,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Unable to broadcast your emergency alert right now.\n\nPlease check your internet connection and try again.',
                style: BrandTypography.body(color: BrandColors.textSecondary),
              ),
              const SizedBox(height: 22),
              AppPillButton(
                label: 'Retry',
                variant: AppPillButtonVariant.primary,
                isFullWidth: true,
                height: 48,
                onPressed: () {
                  Navigator.pop(ctx);
                  _executeSendAlert(state);
                },
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final state = globalRequestFlow.state;

    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(title: 'Review Alert', showBackButton: true),
      body: SafeArea(
        child: Column(
          children: [
            const RapidoStepTracker(
              currentStep: 5,
              totalSteps: 5,
              label: 'Review details & alert donors',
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
                        icon: Iconsax.send_25,
                        text:
                            "Almost ready! Verify the details below and tap Send Alert to notify nearby donors instantly.",
                      ),
                    ),
                    const SizedBox(height: 20),
                    RapidoEntrance(
                      index: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Review Summary',
                            style: BrandTypography.title2(
                              color: BrandColors.brandInk,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ReviewSummaryCard(
                            state: state,
                            safetyNoticeText: loc.t('safety.notice'),
                          ),
                        ],
                      ),
                    ),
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
                  label: loc.t('cta.send'),
                  icon: Iconsax.flash_15,
                  isLoading: _isSending,
                  variant: AppPillButtonVariant.primary,
                  isFullWidth: true,
                  onPressed: _isSending ? null : _onTapSendAlert,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
