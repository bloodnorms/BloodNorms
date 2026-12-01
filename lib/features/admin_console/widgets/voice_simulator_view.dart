// ============================================================================
// BloodNorms | voice_simulator_view.dart
// Modern Minimal Interactive AI Speech Triage Simulator & Verification Sandbox
// ============================================================================

import 'package:flutter/material.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../services/admin_voice_ai_config_service.dart';
import 'voice_simulator_result_card.dart';

class VoiceSimulatorView extends StatefulWidget {
  final void Function(String message) onShowToast;

  const VoiceSimulatorView({
    super.key,
    required this.onShowToast,
  });

  @override
  State<VoiceSimulatorView> createState() => _VoiceSimulatorViewState();
}

class _VoiceSimulatorViewState extends State<VoiceSimulatorView> {
  final TextEditingController _aiTestInputController = TextEditingController(
    text: 'Emergency: need 2 units of B+ blood at Apollo Hospital, Hyderabad for surgery.',
  );
  String _aiTestLanguage = 'en';
  Map<String, dynamic>? _aiTestSimulationResult;
  bool _isAiTesting = false;
  int _aiHumanRating = 5;

  @override
  void dispose() {
    _aiTestInputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI speech triage tester',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: BrandColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Evaluate real clinical entity extraction on sample caller utterances',
                    style: TextStyle(
                      fontFamily: BrandTypography.fontFamily,
                      fontSize: 13,
                      color: BrandColors.textSecondary,
                    ),
                  ),
                ],
              ),
              DropdownButton<String>(
                value: _aiTestLanguage,
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English (India)')),
                  DropdownMenuItem(value: 'te', child: Text('Telugu')),
                  DropdownMenuItem(value: 'hi', child: Text('Hindi')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _aiTestLanguage = val);
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _aiTestInputController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Caller utterance to parse',
            ),
          ),
          const SizedBox(height: 16),
          AppPillButton(
            label: 'Run voice analysis',
            icon: Icons.play_arrow_rounded,
            variant: AppPillButtonVariant.primary,
            isLoading: _isAiTesting,
            onPressed: _isAiTesting ? null : _runVoiceSimulation,
          ),
          const SizedBox(height: 16),
          if (_aiTestSimulationResult != null)
            VoiceSimulatorResultCard(
              result: _aiTestSimulationResult!,
              humanRating: _aiHumanRating,
              onRatingChanged: (star) {
                setState(() => _aiHumanRating = star);
                widget.onShowToast('Saved evaluation score: $star/5 stars');
              },
            ),
        ],
      ),
    );
  }

  Future<void> _runVoiceSimulation() async {
    final text = _aiTestInputController.text.trim();
    if (text.isEmpty) {
      widget.onShowToast('Enter a caller transcript to parse');
      return;
    }
    setState(() => _isAiTesting = true);
    final parsed = AdminVoiceAiConfigService().simulateAITriageResponse(text);
    if (mounted) {
      setState(() {
        _isAiTesting = false;
        _aiTestSimulationResult = {
          'recognized_group': parsed['detected_group'],
          'urgency': parsed['urgency_tier'],
          'hospital': parsed['detected_hospital'],
          'units': parsed['units'] ?? 1,
          'safety_clearance': parsed['detected_group'] != 'Not specified',
        };
      });
      widget.onShowToast('Speech entity extraction completed');
    }
  }
}
