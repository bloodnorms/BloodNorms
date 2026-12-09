// ============================================================================
// BloodNorms | confirm_donation_tab_view.dart
// Blood Bank Console: Confirm Donation Tab with 6-digit PIN Keypad
// ============================================================================

import 'package:iconsax/iconsax.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/supabase_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../../shared/widgets/pin_keypad.dart';
import '../../../shared/widgets/screen_header.dart';
import '../../../shared/widgets/speech_bubble.dart';
import 'donation_confirmation_dialogs.dart';

class ConfirmDonationTabView extends StatefulWidget {
  final VoidCallback onDonationConfirmed;

  const ConfirmDonationTabView({super.key, required this.onDonationConfirmed});

  @override
  State<ConfirmDonationTabView> createState() => _ConfirmDonationTabViewState();
}

class _ConfirmDonationTabViewState extends State<ConfirmDonationTabView> {
  String _enteredCode = '';
  bool _isConfirming = false;

  Future<void> _submitConfirmCode() async {
    if (_enteredCode.length != 6 || _isConfirming) return;
    setState(() => _isConfirming = true);

    try {
      final res = await SupabaseService().confirmBankDonation(
        code: _enteredCode,
      );
      if (!mounted) return;
      setState(() => _enteredCode = '');

      if (res['ok'] == true) {
        showDonationVerifiedSuccessDialog(
          context: context,
          name: res['first_name']?.toString() ?? 'Donor',
          group: res['blood_group']?.toString() ?? 'Blood',
        );
        widget.onDonationConfirmed();
      } else {
        _showToast(res['error']?.toString() ?? 'Invalid or expired pass code');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _enteredCode = '');
        _showToast('Unable to verify code right now. Check connection.');
      }
    } finally {
      if (mounted) setState(() => _isConfirming = false);
    }
  }

  void _showToast(String message) {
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
        behavior: SnackBarBehavior.floating,
        backgroundColor: BrandColors.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BrandColors.surfaceSoft,
      appBar: const ScreenHeader(
        title: 'Confirm Donation',
        showBackButton: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const SpeechBubble(
                icon: Iconsax.verify5,
                text:
                    'Ask the donor for the 6-digit confirmation code shown on their BloodNorms ticket.',
              ),
              const SizedBox(height: 20),
              Text(
                'Enter 6-Digit Code',
                style: BrandTypography.title(color: BrandColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Told by donor upon arrival at blood bank',
                style: BrandTypography.subhead(
                  color: BrandColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              CodeDisplayDots(code: _enteredCode),
              const SizedBox(height: 20),
              if (_isConfirming)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: CircularProgressIndicator(
                    color: BrandColors.primaryAction,
                  ),
                ),
              PinKeypad(
                onDigitPressed: (digit) {
                  if (_enteredCode.length < 6 && !_isConfirming) {
                    setState(() => _enteredCode += digit);
                    if (_enteredCode.length == 6) {
                      _submitConfirmCode();
                    }
                  }
                },
                onDeletePressed: () {
                  if (_enteredCode.isNotEmpty && !_isConfirming) {
                    setState(
                      () => _enteredCode = _enteredCode.substring(
                        0,
                        _enteredCode.length - 1,
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 20),
              AppPillButton(
                label: 'Not Donated / Deferred',
                variant: AppPillButtonVariant.text,
                height: 40,
                onPressed: () => showReasonForNotDonatingSheet(
                  context: context,
                  onRecorded: _showToast,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
