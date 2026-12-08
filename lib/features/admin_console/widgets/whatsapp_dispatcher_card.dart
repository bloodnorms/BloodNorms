// ============================================================================
// BloodNorms | whatsapp_dispatcher_card.dart
// Modern Minimal Live Dispatch Test Bench Card for Meta WhatsApp Cloud API
// ============================================================================

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../shared/services/messaging_service.dart';
import '../../../shared/theme/brand_colors.dart';
import '../../../shared/theme/brand_typography.dart';
import '../../../shared/widgets/app_pill_button.dart';
import '../../donor/services/donor_auth_service.dart';
import 'whatsapp_dispatch_feedback.dart';

export 'whatsapp_dispatch_feedback.dart';

class WhatsAppDispatcherCard extends StatefulWidget {
  final TextEditingController testPhoneController;
  final TextEditingController customTextController;
  final void Function(String message) onShowToast;

  const WhatsAppDispatcherCard({
    super.key,
    required this.testPhoneController,
    required this.customTextController,
    required this.onShowToast,
  });

  @override
  State<WhatsAppDispatcherCard> createState() => _WhatsAppDispatcherCardState();
}

class _WhatsAppDispatcherCardState extends State<WhatsAppDispatcherCard> {
  bool _isWaSending = false;
  String? _waLastDispatchStatus;
  bool? _waLastDispatchSuccess;
  String? _waLastMessageId;
  String? _waLastErrorDetails;

  String? _validatedPhone() {
    final normalized =
        DonorAuthService.normalizeIndianPhone(widget.testPhoneController.text);
    if (normalized == null) {
      widget.onShowToast('Enter a valid 10-digit Indian WhatsApp number.');
    }
    return normalized;
  }

  void _startSending() {
    setState(() {
      _isWaSending = true;
      _waLastDispatchStatus = null;
      _waLastDispatchSuccess = null;
    });
  }

  void _finishSending(WhatsAppDispatchResult res) {
    if (!mounted) return;
    setState(() {
      _isWaSending = false;
      _waLastDispatchSuccess = res.success;
      _waLastDispatchStatus = res.statusCode.toString();
      _waLastMessageId = res.messageId;
      _waLastErrorDetails = res.detailedError ?? res.errorSummary;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandColors.background,
        borderRadius: BorderRadius.circular(BrandColors.radiusCard),
        border: Border.all(color: BrandColors.borderSubtle, width: 1.0),
        boxShadow: BrandColors.shadowSubtle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Live message dispatch test bench',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: BrandColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            'Dispatch interactive test payloads to verify real delivery status',
            style: TextStyle(
              fontFamily: BrandTypography.fontFamily,
              fontSize: 13,
              color: BrandColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final phoneField = TextField(
                controller: widget.testPhoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Recipient phone',
                  hintText: '+91 98XXXXXXXX',
                  prefixIcon:
                      Icon(CupertinoIcons.device_phone_portrait, size: 18),
                ),
              );
              final textField = TextField(
                controller: widget.customTextController,
                decoration: const InputDecoration(
                  labelText: 'Custom alert message',
                ),
              );
              if (constraints.maxWidth < 520) {
                return Column(
                  children: [
                    phoneField,
                    const SizedBox(height: 12),
                    textField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 2, child: phoneField),
                  const SizedBox(width: 14),
                  Expanded(flex: 3, child: textField),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              AppPillButton(
                label: 'Send "hello_world" template',
                icon: CupertinoIcons.paperplane_fill,
                variant: AppPillButtonVariant.primary,
                isLoading: _isWaSending,
                onPressed: _isWaSending ? null : _sendHelloWorldTemplate,
              ),
              AppPillButton(
                label: 'Send urgent blood alert',
                icon: CupertinoIcons.exclamationmark_triangle_fill,
                variant: AppPillButtonVariant.secondary,
                onPressed: _isWaSending ? null : _sendUrgentAlert,
              ),
              AppPillButton(
                label: 'Send custom message',
                icon: CupertinoIcons.chat_bubble_text_fill,
                variant: AppPillButtonVariant.tonal,
                onPressed: _isWaSending ? null : _sendCustomMessage,
              ),
            ],
          ),
          WhatsAppDispatchFeedback(
            isWaSending: _isWaSending,
            lastDispatchSuccess: _waLastDispatchSuccess,
            lastDispatchStatus: _waLastDispatchStatus,
            lastMessageId: _waLastMessageId,
            lastErrorDetails: _waLastErrorDetails,
          ),
        ],
      ),
    );
  }

  Future<void> _sendHelloWorldTemplate() async {
    final phone = _validatedPhone();
    if (phone == null) return;
    _startSending();
    final res = await WhatsAppService().sendTemplateMessage(
      toPhone: phone,
      templateName: 'hello_world',
      languageCode: 'en_US',
    );
    _finishSending(res);
    if (res.success) {
      widget.onShowToast('WhatsApp hello_world delivered');
    } else {
      widget.onShowToast('Delivery failed: ${res.errorSummary}');
    }
  }

  Future<void> _sendUrgentAlert() async {
    final phone = _validatedPhone();
    if (phone == null) return;
    _startSending();
    final res = await WhatsAppService().sendTextMessage(
      toPhone: phone,
      bodyText:
          'URGENT BLOOD ALERT: 2 Units required at Partner Hospital. Can you donate today to save a life? Reply YES to confirm.',
    );
    _finishSending(res);
  }

  Future<void> _sendCustomMessage() async {
    final phone = _validatedPhone();
    if (phone == null) return;
    final text = widget.customTextController.text.trim();
    if (text.isEmpty) {
      widget.onShowToast('Enter a custom message first.');
      return;
    }
    _startSending();
    final res = await WhatsAppService().sendTextMessage(
      toPhone: phone,
      bodyText: text,
    );
    _finishSending(res);
  }
}
