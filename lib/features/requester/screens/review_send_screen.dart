// ============================================================================
// BloodNorms | review_send_screen.dart
// Review & Send screen — Thin Screen Composing Summary Card & Send CTA
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/i18n/app_localizations.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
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

    if (state.hospitalName.isEmpty || state.patientFirstName.isEmpty || state.requesterPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter all required patient and hospital details first.'),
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
          content: Text('Request cancelled — no volunteer donors were contacted.'),
          backgroundColor: BrandColors.textPrimary,
        ),
      );
      return;
    }

    await _executeSendAlert(state);
  }

  Future<bool?> _showGenuineEmergencyDialog(RequestFlowState state) {
    final bg = state.bloodGroup?.label ?? 'O+';
    final hosp = state.hospitalName.isNotEmpty ? state.hospitalName : state.placeLabel;
    final unitWord = state.units == 1 ? 'Unit' : 'Units';

    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: BrandColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
          side: BorderSide(color: BrandColors.statusError.withValues(alpha: 0.35), width: 1.5),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
        contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        title: Row(
          children: [
            const Icon(CupertinoIcons.exclamationmark_triangle_fill, color: BrandColors.statusError, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Confirm Real Emergency',
                style: BrandTypography.title3(color: BrandColors.statusError),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: BrandColors.surfaceSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: BrandColors.borderSubtle),
                  ),
                  child: Text(
                    '$bg • ${state.units} $unitWord • $hosp\nPatient: ${state.patientFirstName}',
                    style: const TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.textPrimary,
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
                    border: Border.all(color: BrandColors.statusError.withValues(alpha: 0.3)),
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
                          color: BrandColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppPillButton(
                label: 'Stop — Only Testing',
                icon: CupertinoIcons.hand_raised_fill,
                variant: AppPillButtonVariant.secondary,
                isFullWidth: true,
                height: 44,
                onPressed: () => Navigator.pop(ctx, false),
              ),
              const SizedBox(height: 10),
              AppPillButton(
                label: 'Yes, Genuine Emergency — Send',
                icon: CupertinoIcons.bolt_fill,
                variant: AppPillButtonVariant.primary,
                isFullWidth: true,
                height: 46,
                onPressed: () => Navigator.pop(ctx, true),
              ),
            ],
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
        hospitalArea: state.hospitalArea.isNotEmpty ? state.hospitalArea : state.placeLabel,
        lat: state.lat,
        lng: state.lng,
        requesterName: state.requesterName.isNotEmpty ? state.requesterName : state.patientFirstName,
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
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: BrandColors.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(BrandColors.radiusDialog),
              side: const BorderSide(color: BrandColors.borderSubtle, width: 1.0),
            ),
            title: Row(
              children: [
                const Icon(CupertinoIcons.exclamationmark_circle_fill, color: BrandColors.statusError, size: 24),
                const SizedBox(width: 8),
                Text('Broadcast Error', style: BrandTypography.title3(color: BrandColors.statusError)),
              ],
            ),
            content: Text(
              'Failed to communicate with Supabase: $e\n\nPlease check your internet connection and try again.',
              style: BrandTypography.body(color: BrandColors.textSecondary),
            ),
            actions: [
              AppPillButton(
                label: 'Retry',
                variant: AppPillButtonVariant.primary,
                height: 40,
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
      appBar: const ScreenHeader(
        title: 'Review Alert',
        showBackButton: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SpeechBubble(
                      icon: CupertinoIcons.paperplane_fill,
                      text: "Almost ready! Verify the details below and tap Send Alert to notify nearby donors instantly.",
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Review Summary',
                      style: BrandTypography.title2(color: BrandColors.textPrimary),
                    ),
                    const SizedBox(height: 16),
                    ReviewSummaryCard(
                      state: state,
                      safetyNoticeText: loc.t('safety.notice'),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: BrandColors.background,
                border: Border(top: BorderSide(color: BrandColors.borderSubtle, width: 1.0)),
              ),
              child: SafeArea(
                top: false,
                child: AppPillButton(
                  label: loc.t('cta.send'),
                  icon: CupertinoIcons.bolt_fill,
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
